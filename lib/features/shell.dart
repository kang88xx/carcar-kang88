import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../app/theme.dart';
import '../core/app_controller.dart';
import '../core/models.dart';
import '../core/native_bridge.dart';
import '../core/device_notifications.dart';
import '../core/repository.dart';
import '../core/widget_links.dart';
import '../shared/components.dart';
import 'parking_form.dart';
import 'management.dart';
import 'widget_guide.dart';

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.controller,
    required this.preferences,
    required this.onLogout,
    this.onAccountDeleted,
    this.notifications,
    this.pendingInvite,
    this.inviteNotice,
    this.onClearInvite,
    this.widgetDestination,
    this.widgetLinkId = 0,
    this.onWidgetLinkHandled,
  });
  final AppController controller;
  final SharedPreferences preferences;
  final Future<void> Function() onLogout;
  final Future<void> Function(AppController controller)? onAccountDeleted;
  final DeviceNotificationController? notifications;
  final String? pendingInvite, inviteNotice;
  final Future<void> Function()? onClearInvite;
  final WidgetDestination? widgetDestination;
  final int widgetLinkId;
  final ValueChanged<int>? onWidgetLinkHandled;
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  static const _bannerKey = 'carcar.home.widget_banner_hidden';
  int _tab = 0;
  final _search = TextEditingController();
  final _scroll = ScrollController();
  bool _parkingFormOpen = false, _widgetLinkScheduled = false;
  bool _joining = false, _loggingOut = false;
  String? _joinError, _logoutError;
  String? _finishedJoin;
  int? _handledWidgetLinkId;
  late bool _bannerHidden = widget.preferences.getBool(_bannerKey) ?? false;
  AppController get c => widget.controller;

  /// Large text can push the record button below the fold of a phone, so there
  /// it stays above the tabs instead of following the location.
  bool _pinsRecord(bool wide) =>
      !wide &&
      _tab == 0 &&
      c.vehicle != null &&
      MediaQuery.textScalerOf(context).scale(16) > 16 * headlineMaxTextScale;
  static const _labels = ['주차 위치', '주차 이력', '우리 가족', '설정'];
  static const _icons = [
    Icons.local_parking_rounded,
    Icons.history_rounded,
    Icons.people_outline_rounded,
    Icons.tune_rounded,
  ];
  @override
  void initState() {
    super.initState();
    c.addListener(_scheduleWidgetLink);
    c.addListener(_finishLateJoin);
    _scheduleWidgetLink();
  }

  @override
  void didUpdateWidget(covariant AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != c) {
      oldWidget.controller.removeListener(_scheduleWidgetLink);
      oldWidget.controller.removeListener(_finishLateJoin);
      c.addListener(_scheduleWidgetLink);
      c.addListener(_finishLateJoin);
    }
    _scheduleWidgetLink();
  }

  /// A join whose answer never came can still have gone through. Then its
  /// invitation is used up and its error is out of date.
  void _finishLateJoin() {
    if (c.lateJoin == null || c.lateJoin == _finishedJoin) return;
    _finishedJoin = c.lateJoin;
    _joinError = null;
    unawaited(widget.onClearInvite?.call());
  }

  void _scheduleWidgetLink() {
    if (_widgetLinkScheduled ||
        widget.widgetDestination == null ||
        widget.widgetLinkId == _handledWidgetLinkId) {
      return;
    }
    _widgetLinkScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _widgetLinkScheduled = false;
      if (!mounted || widget.widgetDestination == null) return;
      final destination = widget.widgetDestination!;
      final id = widget.widgetLinkId;
      if (id == _handledWidgetLinkId) return;
      // A known car is enough to open the camera; a refresh on resume must
      // not hold it back. Without one the request waits for the first load
      // and is dropped if that ends with no car, so it cannot fire later.
      final stranded =
          destination == WidgetDestination.parking && c.vehicle == null;
      if (stranded && c.loading) return;
      _handledWidgetLinkId = id;
      widget.onWidgetLinkHandled?.call(id);
      if (stranded) return;
      _navigate(0);
      if (destination == WidgetDestination.parking) _openParking(camera: true);
    });
  }

  Future<void> _openParking({bool camera = false}) async {
    if (_parkingFormOpen || c.vehicle == null) return;
    _parkingFormOpen = true;
    try {
      final saved = await openParkingForm(context, c, camera: camera);
      // The new location is what a save is checked by: bring it into view.
      if (saved && mounted && _scroll.hasClients) _scroll.jumpTo(0);
    } finally {
      _parkingFormOpen = false;
    }
  }

  @override
  void dispose() {
    c.removeListener(_scheduleWidgetLink);
    c.removeListener(_finishLateJoin);
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _navigate(int index) {
    // The history filter never outlives the visit that typed it.
    _search.clear();
    setState(() => _tab = index);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _hideBanner() async {
    setState(() => _bannerHidden = true);
    try {
      await widget.preferences.setBool(_bannerKey, true);
    } on Object {
      // The banner simply returns next launch if the preference fails.
    }
  }

  /// The floor the launcher icon can show, or null for the plain car: a whole written
  /// location is not readable at the size of the mark.
  String? get _markFloor {
    final floor = c.latest?.floorForIcon;
    return NativeBridge.iconForFloor(floor) == null ? null : floor;
  }

  /// Nothing has ever loaded for this session, so "no vehicle" is unknown, not
  /// confirmed. Onboarding is only for a successful load with zero vehicles.
  bool get _firstLoadFailed =>
      c.vehicle == null && c.lastSynced == null && c.error != null && _tab != 3;

  /// The place on screen comes from this device and the server has not
  /// confirmed it since the app opened.
  bool get _checkingSaved =>
      c.loading &&
      c.lastSynced == null &&
      c.latest != null &&
      !c.isDemo &&
      _tab < 2;

  /// What a failed refresh leaves on screen, and since when it is known.
  String get _refreshFailed {
    if (c.latest == null || c.isDemo) return c.error!;
    final at = c.lastSynced ?? c.lastSeenAt;
    return [
      '최신 위치를 확인하지 못했어요.',
      '${at == null ? '이전' : formatDate(at)}에 확인한 위치예요.',
      if (c.error != connectionProblem) c.error!,
    ].join(' ');
  }

  Future<void> _logout() async {
    if (_loggingOut) return;
    setState(() {
      _loggingOut = true;
      _logoutError = null;
    });
    try {
      await widget.onLogout();
    } on Object catch (e) {
      if (mounted) setState(() => _logoutError = friendlyError(e));
    } finally {
      if (mounted) setState(() => _loggingOut = false);
    }
  }

  /// A received invitation next to an already connected vehicle. Not while
  /// this invitation itself is being joined and is about to be cleared.
  bool get _inviteUnusable =>
      widget.pendingInvite != null &&
      widget.pendingInvite != c.lateJoin &&
      c.vehicle != null &&
      !_joining;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: c,
    builder: (context, _) => LayoutBuilder(
      builder: (context, constraints) {
        final wide =
            constraints.maxWidth >= wideLayoutBreakpoint &&
            constraints.maxHeight >= 520;
        return Scaffold(
          bottomNavigationBar: wide
              ? null
              : _pinsRecord(wide)
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        screenGutter,
                        8,
                        screenGutter,
                        0,
                      ),
                      child: _recordActions(),
                    ),
                    _floatingBar(),
                  ],
                )
              : _floatingBar(),
          body: SafeArea(
            bottom: false,
            child: Row(
              children: [
                if (wide) _sidebar(),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        key: const ValueKey('app-shell-header'),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1056),
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              wide ? 44 : screenGutter,
                              wide ? 38 : 12,
                              wide ? 44 : screenGutter,
                              22,
                            ),
                            child: _top(wide),
                          ),
                        ),
                      ),
                      Expanded(
                        child: RefreshIndicator(
                          onRefresh: c.refresh,
                          child: CustomScrollView(
                            key: const ValueKey('app-shell-scroll'),
                            controller: _scroll,
                            physics: const AlwaysScrollableScrollPhysics(),
                            slivers: [
                              SliverToBoxAdapter(
                                child: Center(
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 1056,
                                    ),
                                    child: Padding(
                                      padding: EdgeInsets.fromLTRB(
                                        wide ? 44 : screenGutter,
                                        0,
                                        wide ? 44 : screenGutter,
                                        40,
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          if (widget.inviteNotice != null)
                                            StatusNotice(
                                              widget.inviteNotice!,
                                              error: true,
                                            ),
                                          if (_logoutError != null)
                                            StatusNotice(
                                              _logoutError!,
                                              error: true,
                                            ),
                                          if (_inviteUnusable)
                                            StatusNotice(
                                              c.isDemo
                                                  ? '가족 초대를 받았어요. 체험을 끝내고 로그인하면 참여할 수 있어요.'
                                                  : '가족 초대를 받았지만 이미 연결된 차량이 있어요. 계정마다 차량 한 대만 사용할 수 있어요.',
                                            ),
                                          if (_inviteUnusable && c.isDemo)
                                            FilledButton(
                                              onPressed: _loggingOut
                                                  ? null
                                                  : _logout,
                                              child: const Text('체험 끝내고 로그인하기'),
                                            ),
                                          if (_inviteUnusable)
                                            TextButton(
                                              onPressed: widget.onClearInvite,
                                              child: const Text('받은 초대 닫기'),
                                            ),
                                          if (c.isDemo && !_pinsRecord(wide))
                                            _demoNotice(),
                                          if (_checkingSaved)
                                            const StatusNotice(
                                              '저장된 위치예요. 최신 위치를 확인하고 있어요.',
                                            )
                                          else if (c.error != null &&
                                              !_firstLoadFailed)
                                            StatusNotice(
                                              _refreshFailed,
                                              error: true,
                                              onRetry: c.refresh,
                                            ),
                                          if (c.widgetWarning != null)
                                            StatusNotice(c.widgetWarning!),
                                          if (c.loading && c.vehicles.isEmpty)
                                            const Padding(
                                              padding: EdgeInsets.symmetric(
                                                vertical: 60,
                                              ),
                                              child: Column(
                                                children: [
                                                  CircularProgressIndicator(),
                                                  SizedBox(height: 16),
                                                  KeepAllText(
                                                    '주차 위치를 불러오는 중이에요',
                                                    textAlign: TextAlign.center,
                                                    style: TextStyle(
                                                      color: Palette.muted,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            )
                                          else if (_firstLoadFailed)
                                            _loadFailed()
                                          else if (c.vehicle == null &&
                                              _tab != 3)
                                            _onboarding()
                                          else
                                            switch (_tab) {
                                              0 => _home(wide),
                                              1 => _history(),
                                              2 => FamilyScreen(controller: c),
                                              _ => SettingsScreen(
                                                controller: c,
                                                preferences: widget.preferences,
                                                onLogout: widget.onLogout,
                                                onAccountDeleted:
                                                    widget.onAccountDeleted,
                                                notifications:
                                                    widget.notifications,
                                              ),
                                            },
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );

  Widget _floatingBar() => SafeArea(
    top: false,
    // Consume the system inset outside the capsule. NavigationBar also uses
    // SafeArea internally, so passing the original inset doubles its height.
    child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: Palette.ink.withValues(alpha: .07),
              blurRadius: 18,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: headlineMaxTextScale,
            child: NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: _navigate,
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              destinations: List.generate(
                4,
                (i) => NavigationDestination(
                  icon: Icon(_icons[i]),
                  label: _labels[i],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _sidebar() => Container(
    width: 224,
    margin: const EdgeInsets.fromLTRB(16, 16, 0, 16),
    child: Surface(
      radius: 28,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 28),
      // Same limit as the bottom bar: the menu has a fixed height to fit.
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: headlineMaxTextScale,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Brand(location: _markFloor),
            ),
            const SizedBox(height: 40),
            ...List.generate(
              4,
              (i) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  shape: const StadiumBorder(),
                  selected: _tab == i,
                  selectedTileColor: Palette.highlight,
                  selectedColor: Palette.ink,
                  leading: Icon(_icons[i]),
                  title: Text(_labels[i], style: AppText.label),
                  onTap: () => _navigate(i),
                ),
              ),
            ),
            const Spacer(),
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text('가족과 함께 기억하는\n우리 차의 자리', style: AppText.caption),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _top(bool wide) {
    final vehicle = c.vehicle;
    final refresh = IconButton(
      tooltip: '최신 위치 새로고침',
      onPressed: c.loading ? null : c.refresh,
      style: IconButton.styleFrom(
        backgroundColor: Colors.white,
        disabledBackgroundColor: Colors.white,
        fixedSize: const Size(48, 48),
      ),
      // Progress shows on the button that was pressed, on every tab.
      icon: c.loading
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.refresh_rounded, size: 21),
    );
    final Widget lead;
    if (_tab != 0) {
      lead = Text(
        _labels[_tab],
        style: Theme.of(
          context,
        ).textTheme.headlineMedium?.copyWith(fontSize: wide ? 30 : 26),
      );
    } else if (vehicle == null) {
      lead = const Align(alignment: Alignment.centerLeft, child: Brand());
    } else {
      // The car this phone follows is the title of home; the mark carries
      // the brand.
      lead = Row(
        children: [
          if (!wide) ...[
            ParkingMark(size: 44, location: _markFloor),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  vehicle.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                // Side by side where both fit, otherwise under each other.
                Wrap(
                  spacing: 8,
                  children: [
                    for (final (text, lines) in [
                      (vehicle.plate, 1),
                      (vehicle.apartment, 2),
                    ])
                      if (text.isNotEmpty)
                        KeepAllText(
                          text,
                          maxLines: lines,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.caption,
                        ),
                  ],
                ),
              ],
            ),
          ),
        ],
      );
    }
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: headlineMaxTextScale,
      child: Row(
        children: [
          Expanded(child: lead),
          const SizedBox(width: 12),
          refresh,
        ],
      ),
    );
  }

  Widget _loadFailed() => Surface(
    child: EmptyState(
      icon: Icons.error_outline_rounded,
      title: '주차 위치를 불러오지 못했어요',
      description: '연결을 확인한 뒤 다시 시도해 주세요.',
      action: FilledButton(onPressed: c.refresh, child: const Text('다시 시도')),
    ),
  );

  /// Joins with the invitation this device received. Membership is created
  /// only by the server check, and only after this explicit tap.
  Future<void> _joinInvited() async {
    final code = widget.pendingInvite;
    final clearInvite = widget.onClearInvite;
    if (_joining || code == null) return;
    setState(() {
      _joining = true;
      _joinError = null;
    });
    try {
      await c.join(code);
      await clearInvite?.call();
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _joinError = friendlyError(e));
      // A used or expired invitation cannot work again: back to the normal card.
      if (e is InvalidInviteException) await clearInvite?.call();
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  Future<void> _createVehicle() async {
    setState(() => _joinError = null);
    if (await openCreateVehicle(context, c)) {
      await widget.onClearInvite?.call();
    }
  }

  Widget _onboarding() {
    final invited = widget.pendingInvite != null;
    final locked = _joining || _loggingOut;
    final card = Surface(
      child: EmptyState(
        icon: Icons.directions_car_outlined,
        title: invited ? '가족 초대를 받았어요' : '차량을 연결해 주세요',
        description: invited ? '가족 차의 주차 위치를 함께 봐요.' : '새로 등록하거나 받은 초대로 참여해요.',
        action: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_joinError != null) StatusNotice(_joinError!, error: true),
            if (invited) ...[
              BusyButton(
                label: '참여하기',
                onPressed: _loggingOut ? null : _joinInvited,
                busy: _joining,
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: locked ? null : _createVehicle,
                child: const Text('새 차량 등록'),
              ),
            ] else ...[
              FilledButton.icon(
                onPressed: locked ? null : _createVehicle,
                icon: const Icon(Icons.add),
                label: const Text('새 차량 등록'),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: locked
                    ? null
                    : () async {
                        setState(() => _joinError = null);
                        if (await openJoinVehicle(context, c)) {
                          await widget.onClearInvite?.call();
                        }
                      },
                child: const Text('받은 초대로 참여'),
              ),
            ],
            TextButton(
              onPressed: locked ? null : _logout,
              child: Text(_loggingOut ? '로그아웃하는 중이에요…' : '로그아웃'),
            ),
          ],
        ),
      ),
    );
    if (!c.shareEnded) return card;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const StatusNotice('이 차량의 공유가 끝났어요. 다시 보려면 가족에게 새 초대를 받아 주세요.'),
        card,
      ],
    );
  }

  Widget _demoNotice() => MediaQuery.withClampedTextScaling(
    maxScaleFactor: headlineMaxTextScale,
    child: const StatusNotice('체험 중 · 기록은 이 기기에만 저장돼요.'),
  );

  Widget _home(bool wide) => LayoutBuilder(
    builder: (context, constraints) {
      final primary = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _locationSign(),
          if (!_pinsRecord(wide)) ...[
            const SizedBox(height: 12),
            _recordActions(),
          ] else if (c.isDemo) ...[
            // The location comes first where little fits above the button.
            const SizedBox(height: 12),
            _demoNotice(),
          ],
        ],
      );
      final secondary = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _familyRow(),
          // The widget has nothing to show before the first record.
          if (!_bannerHidden && c.latest != null) ...[
            const SizedBox(height: 12),
            _widgetBanner(),
          ],
        ],
      );
      if (constraints.maxWidth >= 840) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 6, child: primary),
            const SizedBox(width: 28),
            Expanded(flex: 5, child: secondary),
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [primary, const SizedBox(height: 20), secondary],
      );
    },
  );

  /// One labelled action, and the camera beside it for the hand that is
  /// already holding the phone up to the sign.
  Widget _recordActions() => Row(
    children: [
      Expanded(
        child: BusyButton(
          label: '주차 기록하기',
          icon: Icons.add_rounded,
          singleLine: true,
          onPressed: _openParking,
        ),
      ),
      if (NativeBridge.supportsOcr) ...[
        const SizedBox(width: 8),
        IconButton(
          tooltip: '표지판 바로 촬영',
          onPressed: () => _openParking(camera: true),
          style: IconButton.styleFrom(
            backgroundColor: Palette.highlight,
            foregroundColor: Palette.accentDeep,
            fixedSize: const Size(56, 56),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          ),
          icon: const Icon(Icons.photo_camera_outlined, size: 24),
        ),
      ],
    ],
  );

  /// The last location, lettered like the sign on a garage pillar.
  Widget _locationSign() => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: ColoredBox(
      color: Palette.ink,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 16),
            child: _location(),
          ),
          // A flat band inside the card, clear of its rounded corners.
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: const HazardStripe(height: 6),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _location() {
    const white = Colors.white;
    final r = c.latest;
    if (r == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            KeepAllText(
              '아직 주차 기록이 없어요',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                letterSpacing: -.8,
                height: 1.3,
                color: white,
              ),
            ),
            SizedBox(height: 8),
            KeepAllText(
              '아래 버튼을 눌러 첫 위치를 남겨보세요.',
              style: TextStyle(color: Palette.onInkMuted),
            ),
          ],
        ),
      );
    }
    final description = floorDescription(r.floor);
    final author = c.author(r.createdBy);
    final attribution = r.createdBy == c.repository.userId && author == '나'
        ? '내 기록'
        : '$author님 기록';
    final floor = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          r.floor,
          style: TextStyle(
            fontSize: description == null ? 40 : 64,
            height: 1.1,
            fontWeight: FontWeight.w700,
            letterSpacing: -2,
            color: white,
          ),
        ),
        if (description != null)
          Text(
            description,
            style: AppText.body.copyWith(color: Palette.onInkMuted),
          ),
      ],
    );
    final details = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          zoneLabel(r.zone),
          style: const TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w700,
            height: 1.25,
            letterSpacing: -1,
            color: white,
          ),
        ),
        if (r.spot.isNotEmpty)
          Text(
            spotLabel(r.spot),
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              height: 1.25,
              color: white,
            ),
          ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: headlineMaxTextScale,
          child: Text(
            '마지막 주차 위치',
            style: AppText.caption.copyWith(
              fontWeight: FontWeight.w700,
              color: Palette.onInkMuted,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Semantics(
          label: '마지막 주차 위치 ${r.position}',
          excludeSemantics: true,
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: headlineMaxTextScale,
            child: r.locationLabel.isNotEmpty
                ? _SignText(r.locationLabel)
                : Wrap(
                    spacing: 18,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [floor, details],
                  ),
          ),
        ),
        if (r.note.isNotEmpty) ...[
          const SizedBox(height: 12),
          KeepAllText(r.note, style: AppText.body.copyWith(color: white)),
        ],
        const SizedBox(height: 12),
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: metaMaxTextScale,
          child: Wrap(
            spacing: 8,
            children: [
              for (final text in [formatDate(r.createdAt), attribution])
                KeepAllText(
                  text,
                  style: AppText.body.copyWith(color: Palette.onInkMuted),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _widgetBanner() => Surface(
    padding: const EdgeInsets.fromLTRB(20, 8, 12, 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 12),
          child: Icon(Icons.widgets_outlined, color: Palette.ink, size: 24),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(4, 12, 0, 0),
                child: KeepAllText('위젯에서 바로 보고 찍어요.'),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                ),
                onPressed: () => showWidgetGuide(context),
                child: const Text('추가 방법 보기'),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: _hideBanner,
          tooltip: '위젯 안내 닫기',
          icon: const Icon(Icons.close_rounded, size: 20),
        ),
      ],
    ),
  );

  Widget _familyRow() => Surface(
    padding: EdgeInsets.zero,
    child: InkWell(
      onTap: () => _navigate(2),
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 14, 16),
        child: Row(
          children: [
            SizedBox(
              height: 32,
              width: 32.0 + 24.0 * (c.members.take(3).length - 1).clamp(0, 2),
              child: Stack(
                children: [
                  for (final (i, m) in c.members.take(3).indexed)
                    Positioned(
                      left: i * 24,
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: i.isEven ? Palette.tint : Palette.highlight,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          m.name.characters.first,
                          // Fixed: the circle does not grow with the text.
                          textScaler: TextScaler.noScaling,
                          style: AppText.caption.copyWith(
                            fontWeight: FontWeight.w700,
                            color: Palette.ink,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: KeepAllText(
                c.isDemo
                    ? '가족 공유를 둘러보세요'
                    : c.members.length <= 1
                    ? '가족을 초대해 함께 확인해 보세요'
                    : '${c.members.length}명이 함께 위치를 확인하고 있어요',
                style: AppText.body.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: Palette.muted,
              size: 22,
            ),
          ],
        ),
      ),
    ),
  );

  Widget _recordList(List<ParkingRecord> records) => Surface(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
    child: Column(
      children: [
        for (final (i, r) in records.indexed)
          _recordRow(r, last: i == records.length - 1),
      ],
    ),
  );

  Widget _recordRow(ParkingRecord r, {bool last = false}) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 15),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: Palette.canvas,
                shape: BoxShape.circle,
              ),
              child: r.locationLabel.isNotEmpty
                  ? const Icon(Icons.location_on_outlined)
                  : Text(
                      r.floor,
                      style: AppText.label.copyWith(letterSpacing: -.5),
                    ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  KeepAllText(
                    r.locationLabel.isNotEmpty
                        ? r.locationLabel
                        : '${zoneLabel(r.zone)}${r.spot.isEmpty ? '' : ' · ${spotLabel(r.spot)}'}',
                    style: AppText.label,
                  ),
                  const SizedBox(height: 4),
                  KeepAllText(
                    '${c.author(r.createdBy)} · ${formatDate(r.createdAt)}',
                    style: AppText.caption,
                  ),
                  if (_tab == 1 && r.note.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: KeepAllText(r.note, style: AppText.caption),
                    ),
                ],
              ),
            ),
            if (r.id == c.latest?.id)
              Container(
                margin: const EdgeInsets.only(left: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: const ShapeDecoration(
                  color: Palette.signal,
                  shape: StadiumBorder(),
                ),
                child: Text(
                  '최근',
                  style: AppText.caption.copyWith(
                    color: Palette.ink,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                ),
              ),
          ],
        ),
      ),
      if (!last) const Divider(),
    ],
  );

  Widget _history() {
    final blank = _search.text.trim().isEmpty;
    final query = _searchPattern(_search.text);
    final results = c.records
        .where(
          (r) =>
              blank ||
              query != null &&
                  [
                    ..._placeNames(r),
                    r.note,
                    c.author(r.createdBy),
                  ].any((text) => query.hasMatch(text.toLowerCase())),
        )
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _search,
          decoration: InputDecoration(
            fillColor: Colors.white,
            contentPadding: labellessFieldPadding,
            hintText: '주차 위치 검색',
            prefixIcon: const Icon(Icons.search_rounded, color: Palette.muted),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: '검색어 지우기',
                    onPressed: () => setState(_search.clear),
                    icon: const Icon(
                      Icons.cancel_rounded,
                      size: 22,
                      color: Palette.muted,
                    ),
                  ),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 20),
        if (results.isEmpty)
          Surface(
            child: EmptyState(
              icon: Icons.history_rounded,
              title: _search.text.isEmpty ? '아직 주차 이력이 없어요' : '검색한 기록이 없어요',
              description: _search.text.isEmpty
                  ? '주차 위치를 기록하면 이곳에 차례로 쌓여요.'
                  : !c.isDemo && c.records.length >= recordHistoryLimit
                  ? '최근 $recordHistoryLimit건에서 찾지 못했어요.'
                  : '위치에 적힌 다른 글자로 검색해 보세요.',
            ),
          )
        else
          _recordList(results),
      ],
    );
  }
}

/// How a place is spaced, dotted or hyphenated never decides whether it is
/// found, but numbers stay whole: 24 is neither B2 4 nor the end of 124.
/// Null when nothing but separators was typed.
RegExp? _searchPattern(String typed) {
  const separator = r'[\s·\-‐–—]';
  final pattern = StringBuffer();
  var gap = false;
  bool? afterDigit;
  for (final char in typed.toLowerCase().characters) {
    if (RegExp(separator).hasMatch(char)) {
      gap = true;
      continue;
    }
    final digit = RegExp(r'^\d').hasMatch(char);
    if (afterDigit == null) {
      if (digit) pattern.write(r'(?<!\d)');
    } else if (!(digit && afterDigit)) {
      pattern.write('$separator*');
    } else if (gap) {
      pattern.write('$separator+');
    }
    pattern.write(RegExp.escape(char));
    afterDigit = digit;
    gap = false;
  }
  return afterDigit == null ? null : RegExp(pattern.toString());
}

/// Every way the place of [r] is usually written. The parts stay in one string
/// each, so C24 and B2 C구역 are found as well as B2 alone.
List<String> _placeNames(ParkingRecord r) {
  if (r.locationLabel.isNotEmpty) return [r.locationLabel];
  final zone = zoneLabel(r.zone);
  return [
    for (final floor in {r.floor, floorDescription(r.floor) ?? r.floor})
      for (final name in {zone, zone.substring(0, zone.length - 2)})
        '$floor $name ${r.spot.isEmpty ? '' : spotLabel(r.spot)}',
  ];
}

/// A written location at the largest size that fits, as on a painted sign.
/// A long one steps down and is always shown whole.
class _SignText extends StatelessWidget {
  const _SignText(this.text);
  final String text;

  static const _steps = [(60.0, 1), (52.0, 1), (44.0, 1), (40.0, 2), (34.0, 2)];

  static TextStyle _style(double size) => TextStyle(
    fontFamily: 'NotoSansKR',
    fontSize: size,
    fontWeight: FontWeight.w700,
    height: 1.2,
    letterSpacing: -size * .03,
    color: Colors.white,
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scaler = MediaQuery.textScalerOf(context);
      var size = 28.0;
      for (final (candidate, lines) in _steps) {
        final painter = TextPainter(
          text: TextSpan(text: text, style: _style(candidate)),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
          maxLines: lines,
        )..layout(maxWidth: constraints.maxWidth);
        final fits = !painter.didExceedMaxLines;
        painter.dispose();
        if (fits) {
          size = candidate;
          break;
        }
      }
      return Text(text, style: _style(size));
    },
  );
}
