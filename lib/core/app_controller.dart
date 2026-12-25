import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'models.dart';
import 'repository.dart';
import 'native_bridge.dart';

class AppController extends ChangeNotifier {
  AppController(
    this.repository, {
    this.preferences,
    this.loadTimeout = const Duration(seconds: 12),
    this.saveTimeout = const Duration(seconds: 15),
    this.now = DateTime.now,
  });
  final ParkingRepository repository;
  final SharedPreferences? preferences;

  /// A stalled connection must end in the normal error path instead of an
  /// endless spinner. Tests shorten these; production keeps the defaults.
  final Duration loadTimeout, saveTimeout;

  /// A retry of the same draft reuses its idempotency key only this soon after
  /// the previous attempt. Tests move [now]; production reads the device time.
  static const retryWindow = Duration(minutes: 2);
  final DateTime Function() now;
  bool _changingWidgetPermission = false;
  String get _widgetPreferenceKey =>
      'carcar.widget.quick_save.${repository.userId}';
  bool get widgetQuickSaveEnabled =>
      !isDemo && (preferences?.getBool(_widgetPreferenceKey) ?? false);
  List<Vehicle> vehicles = [];
  List<ParkingRecord> records = [];
  List<FamilyMember> members = [];
  String? selectedId, error, widgetWarning;
  String? iconWarning;
  bool appActive = true;
  bool _syncingIcon = false, _iconPending = false;
  bool loading = true, saving = false;
  DateTime? lastSynced;

  /// When the server confirmed the copy restored from this device. Null for a
  /// copy kept by a version that did not store it.
  DateTime? lastSeenAt;

  /// A car shared by someone else is no longer available to this account, and
  /// this account did not leave it.
  bool shareEnded = false;
  bool _sharedCar = false;

  /// Asked to leave, answer unknown. Kept with the copy on this device, so a
  /// restart does not call the user's own leaving an ended share.
  bool _leaveRequested = false;

  /// A join without a car whose answer never arrived.
  String? _unansweredJoin;

  /// The invitation of such a join, once the server showed its car after all.
  String? lateJoin;
  bool _disposed = false;
  bool get isDisposed => _disposed;
  int _generation = 0;
  int _nativeGeneration = 0;
  Timer? _refreshTimer;
  String? _pendingFingerprint, _pendingKey;
  DateTime? _pendingAt;
  Vehicle? get vehicle => vehicles.where((v) => v.id == selectedId).firstOrNull;
  ParkingRecord? get latest =>
      records.where((r) => r.id == vehicle?.latestId).firstOrNull;
  bool get isDemo => repository.isDemo;
  bool get isOwner => vehicle?.ownerId == repository.userId;
  String author(String id) =>
      members.where((m) => m.id == id).firstOrNull?.name ?? '이전 구성원';

  /// What this account last saw on this device. A parking garage often has
  /// no signal, and that is exactly where the location is needed: it is shown
  /// from here until the server answers, and the server's answer replaces it.
  static const lastSeenKey = 'carcar.last_seen.v1';

  void _restoreLastSeen() {
    if (isDemo) return;
    try {
      final stored = preferences?.getString(lastSeenKey);
      if (stored == null) return;
      final data = jsonDecode(stored) as Map<String, dynamic>;
      if (data['userId'] != repository.userId) return;
      final seen = Vehicle.fromJson(
        Map<String, dynamic>.from(data['vehicle'] as Map),
      );
      final seenRecords = [
        for (final record in data['records'] as List)
          ParkingRecord.fromJson(Map<String, dynamic>.from(record as Map)),
      ];
      final seenMembers = [
        for (final member in data['members'] as List)
          FamilyMember(
            id: (member as Map)['id'] as String,
            name: member['name'] as String,
            owner: member['owner'] as bool,
          ),
      ];
      final syncedAt = data['syncedAt'];
      lastSeenAt = syncedAt is String ? DateTime.tryParse(syncedAt) : null;
      _leaveRequested = data['leaveRequested'] == true;
      _sharedCar = seen.ownerId != repository.userId && !_leaveRequested;
      vehicles = [seen];
      selectedId = seen.id;
      records = seenRecords;
      members = seenMembers;
    } on Object {
      // An unreadable copy is ignored; the server load decides what is shown.
    }
  }

  Future<void> _rememberLastSeen() async {
    final prefs = preferences;
    // A controller that was replaced must not touch the next account's copy.
    if (prefs == null || isDemo || _disposed) return;
    final current = vehicle;
    final Future<bool> write;
    if (current == null) {
      write = prefs.remove(lastSeenKey);
    } else {
      write = prefs.setString(
        lastSeenKey,
        jsonEncode({
          'userId': repository.userId,
          'syncedAt': (lastSynced ?? lastSeenAt)?.toUtc().toIso8601String(),
          'leaveRequested': _leaveRequested,
          'vehicle': current.toJson(),
          'records': [for (final r in records.take(30)) r.toJson()],
          'members': [
            for (final m in members)
              {'id': m.id, 'name': m.name, 'owner': m.owner},
          ],
        }),
      );
    }
    // The copy is a convenience; failing to keep it never fails a load or save.
    await write.catchError((Object _) => false);
  }

  Future<void> initialize() async {
    _restoreLastSeen();
    repository.watch(
      () => _refreshTimer ??= Timer(const Duration(milliseconds: 300), () {
        _refreshTimer = null;
        unawaited(refresh());
      }),
    );
    await refresh();
  }

  Future<void> refresh({String? select}) async {
    final generation = ++_generation;
    loading = true;
    _notify();
    try {
      final fetched = await repository.vehicles().timeout(loadTimeout);
      if (_disposed || generation != _generation) return;
      final wanted = select ?? selectedId;
      final selected =
          fetched.where((v) => v.id == wanted).firstOrNull ??
          fetched.firstOrNull;
      List<ParkingRecord> newRecords = [];
      List<FamilyMember> newMembers = [];
      if (selected != null) {
        // Membership is checked by both queries, including after a revoked invitation.
        final results = await Future.wait([
          repository.records(selected.id),
          repository.members(selected.id),
        ]).timeout(loadTimeout);
        newRecords = results[0] as List<ParkingRecord>;
        newMembers = results[1] as List<FamilyMember>;
      }
      if (_disposed || generation != _generation) return;
      vehicles = fetched;
      selectedId = selected?.id;
      records = newRecords;
      members = newMembers;
      error = null;
      lastSynced = DateTime.now();
      shareEnded = selected == null && (_sharedCar || shareEnded);
      _sharedCar = selected != null && selected.ownerId != repository.userId;
      _leaveRequested = false;
      unawaited(_rememberLastSeen());
      if (_sharedCar && _unansweredJoin != null) {
        lateJoin = _unansweredJoin;
        _unansweredJoin = null;
        unawaited(_nameJoiner().then((_) => _disposed ? null : refresh()));
      }
      await _syncSnapshot();
    } on Object catch (e) {
      if (_disposed || generation != _generation) return;
      error = friendlyError(e);
      // Never keep protected content visible after a confirmed authorization failure.
      if (error!.contains('권한')) {
        vehicles = [];
        records = [];
        members = [];
        selectedId = null;
        unawaited(_rememberLastSeen());
        await _syncSnapshot();
      }
    } finally {
      if (!_disposed && generation == _generation) {
        loading = false;
        _notify();
      }
    }
  }

  Future<void> selectVehicle(String id) async {
    if (id == selectedId) return;
    selectedId = id;
    records = [];
    members = [];
    _pendingKey = null;
    _pendingFingerprint = null;
    await _syncSnapshot();
    await refresh(select: id);
  }

  Future<ParkingRecord> save(ParkingDraft draft) async {
    if (saving) throw const AppException('이미 저장하고 있어요. 잠시만 기다려 주세요.');
    final current = vehicle;
    if (current == null) throw const AppException('먼저 차량을 등록해 주세요.');
    final validation = draft.validate();
    if (validation != null) throw AppException(validation);
    final fingerprint = '${current.id}\u0000${draft.fingerprint}';
    final attempt = now();
    // The server answers a known key with the record it already stored, and a
    // timed-out request may still have reached it. So only a prompt retry
    // reuses the key; later, the same place is a new parking and a new record.
    if (_pendingFingerprint != fingerprint ||
        attempt.difference(_pendingAt!) > retryWindow) {
      _pendingFingerprint = fingerprint;
      _pendingKey = const Uuid().v4();
    }
    _pendingAt = attempt;
    saving = true;
    _notify();
    try {
      // On timeout the key is kept, so a prompt retry of the same draft cannot
      // create a second record even if the first request reached the server.
      final record = await repository
          .save(current.id, draft, _pendingKey!)
          .timeout(saveTimeout);
      if (_disposed) return record;
      _pendingFingerprint = null;
      _pendingKey = null;
      if (selectedId == current.id) {
        // A load that started before this save must not put its older list
        // back over the record the server just confirmed.
        _generation++;
        loading = false;
        records = [record, ...records.where((r) => r.id != record.id)];
        vehicles = vehicles
            .map(
              (v) => v.id == current.id ? v.copyWith(latestId: record.id) : v,
            )
            .toList();
        error = null;
        lastSynced = DateTime.now();
        unawaited(_rememberLastSeen());
        await _syncSnapshot();
      }
      unawaited(refresh());
      return record;
    } on Object catch (failure) {
      if (friendlyError(failure).contains('권한')) {
        vehicles = [];
        records = [];
        members = [];
        selectedId = null;
        error = friendlyError(failure);
        unawaited(_rememberLastSeen());
        await _syncSnapshot();
      }
      rethrow;
    } finally {
      saving = false;
      _notify();
    }
  }

  Future<void> createVehicle(
    String apartment,
    String plate,
    String name,
    String nickname,
  ) async {
    if (_disposed) throw const AppException('로그인 상태가 바뀌었어요. 다시 시도해 주세요.');
    final String id;
    try {
      id = await answeredWithin(
        saveTimeout,
        repository.createVehicle(
          apartment.trim(),
          plate.trim(),
          name.trim(),
          nickname.trim(),
        ),
      );
    } on Object catch (failure) {
      // Only the same plate means the first attempt went through; a car
      // connected elsewhere is not the one being registered here.
      String bare(String value) => value.replaceAll(RegExp(r'\s'), '');
      if (friendlyError(failure).contains('이미 연결된 차량') &&
          await _alreadyConnected() &&
          bare(vehicle!.plate) == bare(plate)) {
        return;
      }
      rethrow;
    }
    await _loadConnected(id);
  }

  /// The server confirmed a car for this account. If the load that follows
  /// fails, having no car here is unknown, not an answer.
  Future<void> _loadConnected(String? id) async {
    if (vehicle == null) lastSynced = null;
    await refresh(select: id);
  }

  /// Once the server confirms the removal the member is no longer listed, even
  /// when the reload that follows cannot reach the server.
  Future<void> removeMember(String userId) async {
    await answeredWithin(
      saveTimeout,
      repository.removeMember(vehicle!.id, userId),
    );
    if (_disposed) return;
    // A load that started before the removal must not list the member again.
    _generation++;
    loading = false;
    members = members.where((m) => m.id != userId).toList();
    unawaited(_rememberLastSeen());
    _notify();
  }

  /// Once the server confirms leaving, nothing of that car stays on this
  /// device, even when the reload that follows cannot reach the server.
  Future<void> leave() async {
    final current = vehicle;
    if (current == null) return;
    _sharedCar = false;
    _leaveRequested = true;
    await _rememberLastSeen();
    if (_disposed) return;
    await answeredWithin(saveTimeout, repository.leave(current.id));
    if (_disposed) return;
    _sharedCar = _leaveRequested = shareEnded = false;
    _generation++;
    loading = false;
    vehicles = vehicles.where((v) => v.id != current.id).toList();
    selectedId = vehicles.firstOrNull?.id;
    records = [];
    members = [];
    unawaited(_rememberLastSeen());
    notifyListeners();
    await _syncSnapshot();
  }

  /// The server can finish a registration or a join whose answer never
  /// arrived. The retry is then refused as a duplicate although the car is
  /// connected, so a refusal is checked against what the server now holds.
  Future<bool> _alreadyConnected() async {
    await refresh();
    return !_disposed && error == null && vehicle != null;
  }

  Future<void> join(String code) async {
    if (_disposed) throw const AppException('로그인 상태가 바뀌었어요. 다시 시도해 주세요.');
    // Trying again after a late success is still the same join.
    final outside = vehicle == null || code == lateJoin;
    _unansweredJoin = null;
    String? id;
    try {
      id = await answeredWithin(saveTimeout, repository.join(code));
    } on Object catch (failure) {
      final answered =
          failure is InvalidInviteException ||
          friendlyError(failure).contains('이미 연결된 차량');
      // A car that was already here before this attempt proves nothing. One
      // that appeared while waiting for the answer is the answer.
      final joined =
          outside && (_sharedCar || answered && await _alreadyConnected());
      if (!joined) {
        if (outside && !answered) _unansweredJoin = code;
        rethrow;
      }
    }
    await _nameJoiner();
    await _loadConnected(id);
  }

  Future<void> _nameJoiner() async {
    // The server names a joiner without a profile '가족'. Only after it has
    // confirmed the membership, replace that placeholder with the sign-in
    // account name; a name the member chose is never overwritten, and a
    // refused invitation leaves no profile behind.
    final name = repository.accountName;
    if (name != null) {
      try {
        await () async {
          final current = await repository.profileName();
          if (current.isEmpty || current == '가족') {
            await repository.updateProfileName(name);
          }
        }().timeout(const Duration(seconds: 5));
      } on Object {
        // The name is optional and can be set later in settings.
      }
    }
  }

  Map<String, dynamic> get snapshot => {
    'userId': repository.userId,
    'vehicleId': vehicle?.id ?? '',
    'vehicleName': vehicle?.name ?? '',
    'locationLabel': latest?.locationLabel ?? '',
    'floor': latest?.floor ?? '',
    'zone': latest?.zone ?? '',
    'spot': latest?.spot ?? '',
    'updatedAt': latest?.createdAt.toUtc().toIso8601String() ?? '',
    'isDemo': isDemo,
  };
  Future<void> _syncSnapshot() async {
    if (_disposed) return;
    final generation = ++_nativeGeneration;
    final current = vehicle;
    final currentSnapshot = snapshot;
    try {
      if (current == null) {
        await NativeBridge.clearSnapshot();
      } else {
        if (widgetQuickSaveEnabled) {
          final context = repository.widgetSession(current);
          if (context != null) {
            await NativeBridge.updateWidgetSession(context);
          } else {
            await NativeBridge.clearWidgetSession();
          }
        } else {
          await NativeBridge.clearWidgetSession();
        }
        if (_disposed || generation != _nativeGeneration) return;
        await NativeBridge.updateSnapshot(currentSnapshot);
      }
      if (!_disposed && generation == _nativeGeneration) widgetWarning = null;
    } on Object {
      if (!_disposed && generation == _nativeGeneration) {
        widgetWarning = '위젯을 갱신하지 못했어요. 현재 위치는 앱에서 확인해 주세요.';
      }
    }
    unawaited(syncFloorIcon());
  }

  /// This device's choice, not the account's or the vehicle's. It starts off:
  /// iOS confirms every icon change with a system alert the app cannot hide,
  /// and Google Play forbids changing home-screen icons without consent.
  static const floorIconPreferenceKey = 'carcar.floor_icon.enabled';
  bool get floorIconEnabled =>
      preferences?.getBool(floorIconPreferenceKey) ?? false;
  String? get _floorIcon =>
      floorIconEnabled ? NativeBridge.iconForFloor(latest?.floorForIcon) : null;

  Future<void> setFloorIconEnabled(bool enabled) async {
    if (_disposed) throw const AppException('로그인 상태가 바뀌었어요. 다시 시도해 주세요.');
    if (preferences == null ||
        !await preferences!.setBool(floorIconPreferenceKey, enabled)) {
      throw const AppException('기기 설정을 저장하지 못했어요. 다시 시도해 주세요.');
    }
    _notify();
    await syncFloorIcon();
  }

  /// The confirmed record is authoritative. Icon failure never rolls back a save.
  /// While the floor icon is off, this keeps (or once restores) the default icon.
  Future<void> syncFloorIcon() async {
    if (_disposed || !appActive || !NativeBridge.supportsLauncherIcons) return;
    _iconPending = true;
    if (_syncingIcon) return;
    _syncingIcon = true;
    try {
      while (_iconPending && !_disposed && appActive) {
        _iconPending = false;
        final target = _floorIcon;
        try {
          await NativeBridge.syncLauncherIcon(
            target,
            isCurrent: () => !_disposed && appActive && target == _floorIcon,
          );
          if (_disposed) break;
          iconWarning = null;
          if (target != _floorIcon) {
            _iconPending = true;
          }
        } on Object {
          // Shown only on the settings row, next to its retry button.
          if (!_disposed) iconWarning = '아이콘을 바꾸지 못했어요.';
        }
      }
    } finally {
      _syncingIcon = false;
      _notify();
    }
  }

  Future<void> setWidgetQuickSaveEnabled(bool enabled) async {
    if (_disposed) throw const AppException('로그인 상태가 바뀌었어요. 다시 시도해 주세요.');
    if (_changingWidgetPermission) return;
    if (preferences == null || !NativeBridge.supportsOcr) {
      throw const AppException('위젯 바로 기록은 휴대폰 앱에서 설정해 주세요.');
    }
    if (enabled && (isDemo || vehicle == null)) {
      throw const AppException('실제 계정으로 로그인하고 차량을 선택해 주세요.');
    }
    _changingWidgetPermission = true;
    _nativeGeneration++;
    try {
      if (enabled) {
        final context = repository.widgetSession(vehicle!);
        if (context == null) {
          throw const AppException('로그인을 갱신한 뒤 다시 허용해 주세요.');
        }
        await NativeBridge.updateWidgetSession(context);
      } else {
        await NativeBridge.clearWidgetSession();
      }
      if (_disposed) throw const AppException('로그인 상태가 바뀌었어요. 다시 시도해 주세요.');
      if (!await preferences!.setBool(_widgetPreferenceKey, enabled)) {
        await NativeBridge.clearWidgetSession();
        throw const AppException('기기 설정을 저장하지 못했어요. 다시 시도해 주세요.');
      }
      widgetWarning = null;
      await _syncSnapshot();
    } finally {
      _changingWidgetPermission = false;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _nativeGeneration++;
    _refreshTimer?.cancel();
    unawaited(repository.dispose());
    super.dispose();
  }
}
