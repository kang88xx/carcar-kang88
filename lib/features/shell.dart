import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../app/theme.dart';
import '../core/app_controller.dart';
import '../core/models.dart';
import '../core/device_notifications.dart';
import '../core/native_bridge.dart';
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
  bool _joining = false;
  String? _joinError;
  int? _handledWidgetLinkId;
  late bool _bannerHidden = widget.preferences.getBool(_bannerKey) ?? false;
  AppController get c => widget.controller;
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
    _scheduleWidgetLink();
  }

  @override
  void didUpdateWidget(covariant AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != c) {
      oldWidget.controller.removeListener(_scheduleWidgetLink);
      c.addListener(_scheduleWidgetLink);
    }
    _scheduleWidgetLink();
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
      if (destination == WidgetDestination.parking &&
          (c.loading || c.vehicle == null)) {
        return;
      }
      final id = widget.widgetLinkId;
      if (id == _handledWidgetLinkId) return;
      _handledWidgetLinkId = id;
      widget.onWidgetLinkHandled?.call(id);
      _navigate(0);
      if (destination == WidgetDestination.parking) _openParking(camera: true);
    });
  }

  Future<void> _openParking({bool camera = false}) async {
    if (_parkingFormOpen || c.vehicle == null) return;
    _parkingFormOpen = true;
    try {
      await openParkingForm(context, c, camera: camera);
    } finally {
      _parkingFormOpen = false;
    }
  }

  @override
  void dispose() {
    c.removeListener(_scheduleWidgetLink);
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

  String? get _myName {
    final name = c.members
        .where((m) => m.id == c.repository.userId)
        .map((m) => m.name.trim())
        .firstOrNull;
    // '나' and '가족' are the server's placeholders, not a name to greet by.
    return name == null || name.isEmpty || name == '나' || name == '가족'
        ? null
        : name;
  }

  /// Floor shown inside the brand pin: only floors that also have a launcher
  /// icon, so the header never promises an icon the device cannot show.
  String? get _markFloor {
    final floor = c.latest?.floor;
    return NativeBridge.iconForFloor(floor) == null
        ? null
        : floor!.trim().toUpperCase();
  }

  /// Nothing has ever loaded for this session, so "no vehicle" is unknown, not
  /// confirmed. Onboarding is only for a successful load with zero vehicles.
  bool get _firstLoadFailed =>
      c.vehicle == null && c.lastSynced == null && c.error != null && _tab != 3;

  /// A received invitation next to an already connected vehicle. Not while
  /// this invitation itself is being joined and is about to be cleared.
  bool get _inviteUnusable =>
      widget.pendingInvite != null && c.vehicle != null && !_joining;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: c,
    builder: (context, _) => LayoutBuilder(
      builder: (context, constraints) {
        final wide =
            constraints.maxWidth >= wideLayoutBreakpoint &&
            constraints.maxHeight >= 520;
        return Scaffold(
          bottomNavigationBar: wide ? null : _floatingBar(),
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
                              wide ? 44 : 20,
                              wide ? 38 : 12,
                              wide ? 44 : 20,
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
                                        wide ? 44 : 20,
                                        0,
                                        wide ? 44 : 20,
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
                                          if (_inviteUnusable)
                                            StatusNotice(
                                              '가족 초대를 받았지만 이미 연결된 차량이 있어요. 계정마다 차량 한 대만 사용할 수 있어요.',
                                            ),
                                          if (_inviteUnusable)
                                            TextButton(
                                              onPressed: widget.onClearInvite,
                                              child: const Text('받은 초대 닫기'),
                                            ),
                                          if (c.isDemo)
                                            const StatusNotice(
                                              '체험 중 · 기록은 이 기기에만 저장돼요.',
                                            ),
                                          if (c.error != null &&
                                              !_firstLoadFailed)
                                            StatusNotice(
                                              c.error!,
                                              error: true,
                                              onRetry: c.refresh,
                                            ),
                                          if (c.widgetWarning != null)
                                            StatusNotice(c.widgetWarning!),
                                          if (c.loading && c.vehicles.isEmpty)
                                            const Padding(
                                              padding: EdgeInsets.all(60),
                                              child: Center(
                                                child:
                                                    CircularProgressIndicator(),
                                              ),
                                            )
                                          else if (_firstLoadFailed)
                                            _loadFailed()
                                          else if (c.vehicle == null &&
                                              _tab != 3)
                                            _onboarding()
                                          else
                                            switch (_tab) {
                                              0 => _home(),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Brand(floor: _markFloor),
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
                title: Text(
                  _labels[i],
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                onTap: () => _navigate(i),
              ),
            ),
          ),
          const Spacer(),
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              '가족과 함께 기억하는\n우리 차의 자리',
              style: TextStyle(color: Palette.muted, fontSize: 12, height: 1.8),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _top(bool wide) {
    final name = _myName;
    final headline = switch (_tab) {
      0 => greetingFor(DateTime.now(), name: name),
      _ => _labels[_tab],
    };
    final title = MediaQuery.withClampedTextScaling(
      maxScaleFactor: headlineMaxTextScale,
      child: Text(
        headline,
        style: Theme.of(context).textTheme.headlineMedium?.copyWith(
          fontSize: wide
              ? 32
              : MediaQuery.sizeOf(context).width < 360
              ? 22
              : 27,
        ),
      ),
    );
    final controls = <Widget>[
      IconButton(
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
      ),
      const SizedBox(width: 8),
      IconButton(
        tooltip: '설정 열기',
        onPressed: () => _navigate(3),
        style: IconButton.styleFrom(
          backgroundColor: Palette.accent,
          fixedSize: const Size(48, 48),
        ),
        icon: Text(
          name == null ? '나' : name.characters.first,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
    ];
    if (_tab == 0) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (!wide)
                Expanded(child: Brand(floor: _markFloor))
              else
                const Spacer(),
              ...controls,
            ],
          ),
          const SizedBox(height: 12),
          Text(
            headline,
            style: const TextStyle(color: Palette.muted, fontSize: 14),
          ),
        ],
      );
    }
    if (wide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: title,
            ),
          ),
          const SizedBox(width: 12),
          ...controls,
        ],
      );
    }
    // Phones: controls sit in their own row so the greeting keeps the full
    // width and Korean words do not break syllable by syllable.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(mainAxisAlignment: MainAxisAlignment.end, children: controls),
        const SizedBox(height: 4),
        title,
      ],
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
    return Surface(
      child: EmptyState(
        icon: Icons.directions_car_outlined,
        title: invited ? '가족 초대를 받았어요' : '우리 가족의 차 한 대',
        description: invited ? '가족 차의 주차 위치를 함께 봐요.' : '가족 차에는 받은 초대로 참여해요.',
        action: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_joinError != null) StatusNotice(_joinError!, error: true),
            if (invited) ...[
              BusyButton(
                label: '참여하기',
                onPressed: _joinInvited,
                busy: _joining,
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: _joining ? null : _createVehicle,
                child: const Text('새 차량 등록'),
              ),
            ] else ...[
              FilledButton.icon(
                onPressed: _createVehicle,
                icon: const Icon(Icons.add),
                label: const Text('새 차량 등록'),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () async {
                  setState(() => _joinError = null);
                  if (await openJoinVehicle(context, c)) {
                    await widget.onClearInvite?.call();
                  }
                },
                child: const Text('받은 초대로 참여'),
              ),
            ],
            TextButton(
              onPressed: _joining ? null : widget.onLogout,
              child: const Text('로그아웃'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _home() => LayoutBuilder(
    builder: (context, constraints) {
      final primary = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [_vehicleHeading(), const SizedBox(height: 18), _heroGroup()],
      );
      final secondary = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The widget has nothing to show before the first record.
          if (!_bannerHidden && c.latest != null) ...[
            _widgetBanner(),
            const SizedBox(height: 24),
          ],
          _familyRow(),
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
        children: [primary, const SizedBox(height: 24), secondary],
      );
    },
  );

  Widget _vehicleHeading() {
    final vehicle = c.vehicle!;
    return Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Icon(Icons.directions_car_outlined, size: 26),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(vehicle.name, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 3),
              Text(
                '${vehicle.plate} · ${vehicle.apartment}',
                style: const TextStyle(color: Palette.muted, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _heroGroup() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: Palette.line),
          borderRadius: BorderRadius.circular(18),
        ),
        child: _locationCard(),
      ),
      const SizedBox(height: 14),
      BusyButton(
        label: '주차 기록하기',
        icon: Icons.add_rounded,
        onPressed: _openParking,
      ),
    ],
  );

  Widget _locationCard() {
    final r = c.latest;
    if (r == null) {
      return const EmptyState(
        icon: Icons.local_parking_rounded,
        title: '아직 주차 기록이 없어요',
        description: '아래 버튼을 눌러 첫 위치를 남겨보세요.',
      );
    }
    final description = floorDescription(r.floor);
    final author = c.author(r.createdBy);
    final attribution = r.createdBy == c.repository.userId && author == '나'
        ? '내 기록'
        : '$author님 기록';
    final floor = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      constraints: const BoxConstraints(minWidth: 88),
      decoration: BoxDecoration(
        color: Palette.tint,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            r.floor,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: description == null ? 36 : 46,
              height: 1.14,
              fontWeight: FontWeight.w700,
              letterSpacing: -1.5,
              color: Palette.accentDeep,
            ),
          ),
          if (description != null)
            Text(
              description,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: Palette.accentDeep),
            ),
        ],
      ),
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
          ),
        ),
        if (r.spot.isNotEmpty)
          Text(
            spotLabel(r.spot),
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              height: 1.25,
            ),
          ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Row(
          children: [
            Icon(Icons.location_on_outlined, size: 16, color: Palette.muted),
            SizedBox(width: 6),
            Expanded(
              child: Text(
                '마지막 주차 위치',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Palette.muted,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Semantics(
          label: '마지막 주차 위치 ${r.position}',
          excludeSemantics: true,
          child: r.locationLabel.isNotEmpty
              ? Text(
                  r.locationLabel,
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                )
              : Wrap(
                  spacing: 16,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [floor, details],
                ),
        ),
        if (r.note.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(r.note, style: const TextStyle(fontSize: 14, height: 1.6)),
        ],
        const SizedBox(height: 14),
        const Divider(color: Palette.line, height: 1),
        const SizedBox(height: 10),
        Row(
          children: [
            const Icon(Icons.history, size: 16, color: Palette.muted),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${formatDate(r.createdAt)} · $attribution',
                style: const TextStyle(fontSize: 13, color: Palette.muted),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _widgetBanner() => Surface(
    padding: const EdgeInsets.fromLTRB(20, 18, 12, 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 2),
              child: Icon(Icons.widgets_outlined, color: Palette.ink, size: 24),
            ),
            const SizedBox(width: 14),
            const Expanded(
              child: Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text(
                  '위젯에서 주차 위치를 보고, ‘주차 기록’을 눌러 표지판을 바로 찍어요.',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    height: 1.5,
                  ),
                ),
              ),
            ),
            IconButton(
              onPressed: _hideBanner,
              tooltip: '위젯 안내 닫기',
              icon: const Icon(Icons.close_rounded, size: 20),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.only(left: 38),
          child: TextButton(
            onPressed: () => showWidgetGuide(context),
            child: const Text('추가 방법 보기'),
          ),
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
              width: 32.0 + 20.0 * (c.members.take(3).length - 1).clamp(0, 2),
              child: Stack(
                children: [
                  for (final (i, m) in c.members.take(3).indexed)
                    Positioned(
                      left: i * 20,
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
                          style: const TextStyle(
                            fontSize: 11,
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
              child: Text(
                c.isDemo
                    ? '가족과 함께 사용하는 모습을 둘러보세요'
                    : c.members.length <= 1
                    ? '가족을 초대해 함께 확인해 보세요'
                    : '${c.members.length}명이 함께 위치를 확인하고 있어요',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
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
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        letterSpacing: -.5,
                      ),
                    ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    r.locationLabel.isNotEmpty
                        ? r.locationLabel
                        : '${zoneLabel(r.zone)}${r.spot.isEmpty ? '' : ' · ${spotLabel(r.spot)}'}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${c.author(r.createdBy)} · ${formatDate(r.createdAt)}',
                    style: const TextStyle(color: Palette.muted, fontSize: 12),
                  ),
                  if (_tab == 1 && r.note.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        r.note,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Palette.muted,
                        ),
                      ),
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
                  color: Palette.highlight,
                  shape: StadiumBorder(),
                ),
                child: const Text(
                  '최근',
                  style: TextStyle(
                    color: Palette.ink,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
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
    final results = c.records
        .where(
          (r) =>
              '${r.locationLabel} ${r.floor} ${r.zone} ${r.spot} ${r.note} ${c.author(r.createdBy)}'
                  .toLowerCase()
                  .contains(_search.text.toLowerCase()),
        )
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _search,
          decoration: const InputDecoration(
            fillColor: Colors.white,
            hintText: '주차 위치 또는 메모 검색',
            prefixIcon: Icon(Icons.search_rounded, color: Palette.muted),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 20),
        if (results.isEmpty)
          Surface(
            child: EmptyState(
              icon: Icons.history_rounded,
              title: _search.text.isEmpty ? '아직 기록이 없어요' : '검색한 기록이 없어요',
              description: _search.text.isEmpty
                  ? '주차 위치를 기록하면 이곳에 차례로 쌓여요.'
                  : '위치에 적힌 다른 글자로 검색해 보세요.',
            ),
          )
        else
          _recordList(results),
      ],
    );
  }
}
