import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../app/theme.dart';
import '../core/app_controller.dart';
import '../core/models.dart';
import '../core/native_bridge.dart';
import '../core/repository.dart';
import '../shared/components.dart';

Future<void> openParkingForm(
  BuildContext context,
  AppController controller, {
  bool camera = false,
}) async {
  await showSheetDialog<void>(
    context,
    builder: (_) =>
        ParkingForm(controller: controller, startWithCamera: camera),
  );
}

class ParkingForm extends StatefulWidget {
  const ParkingForm({
    super.key,
    required this.controller,
    this.startWithCamera = false,
  });
  final AppController controller;
  final bool startWithCamera;
  @override
  State<ParkingForm> createState() => _ParkingFormState();
}

class _ParkingFormState extends State<ParkingForm> {
  String? _error, _ocrNotice, _recognizedText;
  List<String> _lines = [];
  final _location = TextEditingController();
  final _floor = TextEditingController();
  final _zone = TextEditingController();
  final _spot = TextEditingController();
  bool _structured = false, _directInput = false;
  bool _busy = false, _scanning = false, _dirty = false;
  // The field holds a place picked from history, not something written here.
  bool _picked = false;
  late final String _vehicleId;
  @override
  void initState() {
    super.initState();
    _vehicleId = widget.controller.vehicle!.id;
    if (widget.startWithCamera) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _capture());
    }
  }

  @override
  void dispose() {
    _location.dispose();
    _floor.dispose();
    _zone.dispose();
    _spot.dispose();
    super.dispose();
  }

  Future<void> _capture({bool gallery = false}) async {
    if (!mounted || _busy || _scanning) return;
    if (!NativeBridge.supportsOcr) {
      setState(
        () => _ocrNotice =
            '사진 인식은 Android·iPhone 앱에서 사용할 수 있어요. 주차 위치를 직접 입력해 주세요.',
      );
      return;
    }
    setState(() {
      _scanning = true;
      _error = null;
    });
    try {
      final photo = await ImagePicker().pickImage(
        source: gallery ? ImageSource.gallery : ImageSource.camera,
        maxWidth: 2200,
        imageQuality: 90,
      );
      if (photo == null || !mounted) return;
      final lines = await NativeBridge.recognizeText(
        photo.path,
      ).timeout(const Duration(seconds: 30));
      if (!mounted) return;
      final vehicle = widget.controller.vehicle;
      if (vehicle == null || vehicle.id != _vehicleId) return;
      final text = lines.map((line) => line.text).join('\n');
      final sign = readSign(
        lines,
        floors: vehicle.floors,
        zones: vehicle.zones,
        history: widget.controller.records.map((r) => r.locationLabel),
      );
      // The chosen lines lead so a wrong guess is one tap from the right one,
      // and lines kept from an earlier photo can still be taken out.
      _lines = {
        ...sign.picked,
        ..._held().keys,
        // Phone numbers and height limits are not offered as a location.
        ...sign.ranked.where((line) => !noticeLine.hasMatch(line)),
      }.take(6).toList();
      if (!_structured) {
        setState(() {
          _recognizedText = text;
          if (sign.picked.isEmpty) {
            _ocrNotice = '글자를 읽지 못했어요. 다시 찍거나 위치를 입력해 주세요.';
            return;
          }
          // Floor and zone can be on separate signs.
          // A place picked from history gives way to the sign in the photo.
          if (_picked) _location.clear();
          _picked = false;
          _location.text = [
            _location.text.trim(),
            ...sign.picked.where((line) => !_hasLine(line)),
          ].where((part) => part.isNotEmpty).join(' ');
          _dirty = true;
          _ocrNotice = _lines.length > 1
              ? '사진에서 읽은 위치예요. 다르면 아래에서 골라 주세요.'
              : '사진에서 읽은 위치예요. 확인하고 저장해 주세요.';
        });
        return;
      }
      final suggestion = parseParkingText(
        text,
        floors: vehicle.floors,
        zones: vehicle.zones,
      );
      setState(() {
        _directInput = true;
        _recognizedText = suggestion.rawText.trim();
        if (suggestion.found) {
          // Floor and zone can be on separate signs.
          if (suggestion.floor != null) _floor.text = suggestion.floor!;
          if (suggestion.zone != null) _zone.text = suggestion.zone!;
          if (suggestion.spot != null) _spot.text = suggestion.spot!;
          _dirty = true;
          _ocrNotice = '읽힌 항목만 채웠어요. 층수와 구역을 확인해 주세요.';
        } else {
          _ocrNotice = '위치를 구분하지 못했어요. 직접 입력하거나 다시 촬영해 주세요.';
        }
      });
    } on PlatformException catch (e) {
      if (mounted) {
        setState(
          () => _error =
              e.code.contains('denied') || e.code.contains('permission')
              ? '카메라·사진 접근이 허용되지 않았어요. 기기 설정에서 허용하거나 직접 입력해 주세요.'
              : '사진을 읽지 못했어요. 다시 촬영하거나 직접 입력해 주세요.',
        );
      }
    } on Object {
      if (mounted) setState(() => _error = '사진을 읽지 못했어요. 직접 선택해서 기록할 수 있어요.');
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _close() async {
    if (_busy || _scanning) return;
    if (_dirty &&
        !await confirmAction(
          context,
          title: '기록을 그만둘까요?',
          message: '입력한 내용은 저장되지 않아요.',
          action: '나가기',
        )) {
      return;
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _save() async {
    if (widget.controller.vehicle?.id != _vehicleId) {
      setState(() => _error = '선택된 차량이 변경되었어요. 창을 닫고 다시 기록해 주세요.');
      return;
    }
    final draft = _structured
        ? ParkingDraft(
            floor: _floor.text.trim(),
            zone: _zone.text.trim(),
            spot: _spot.text.trim(),
          )
        : ParkingDraft(locationLabel: _location.text.trim());
    final validation = !_structured && draft.locationLabel.isEmpty
        ? '주차 위치를 입력해 주세요.'
        : draft.validate();
    if (validation != null) {
      setState(() => _error = validation);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final record = await widget.controller.save(draft);
      if (!mounted) return;
      // Only a confirmed save is felt, never an attempt.
      HapticFeedback.successNotification();
      Navigator.pop(context);
      showMessage(
        context,
        widget.controller.isDemo
            ? '체험 기록을 이 기기에 저장했어요.'
            : '${record.position}에 주차 기록을 저장했어요.',
      );
    } on Object catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vehicle = widget.controller.vehicle;
    final locked = _busy || _scanning;
    final held = _held();
    final recent = _recent();
    return PopScope(
      canPop: !_busy && !_scanning && !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: SheetDialog(
        title: '어디에 주차했나요?',
        closeTooltip: '기록 창 닫기',
        onClose: locked ? null : _close,
        footer: _confirmation(),
        horizontalPadding: 16,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!_structured) ...[
              TextField(
                controller: _location,
                enabled: !locked,
                maxLength: maxLocationLabelLength,
                maxLengthEnforcement: MaxLengthEnforcement.none,
                textInputAction: TextInputAction.done,
                // The value to check before saving reads larger than its hint.
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -.4,
                  color: Palette.ink,
                ),
                decoration: InputDecoration(
                  counterText:
                      _location.text.runes.length <= maxLocationLabelLength
                      ? ''
                      : null,
                  labelText: '주차 위치',
                  hintText: '예: 103동 P-27 또는 정문 옆',
                  hintStyle: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w400,
                    letterSpacing: -.3,
                    color: Palette.muted,
                  ),
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                  suffixIcon: _location.text.isEmpty || locked
                      ? null
                      : IconButton(
                          tooltip: '위치 지우기',
                          onPressed: () {
                            _location.clear();
                            _edited('');
                          },
                          icon: const Icon(
                            Icons.cancel_rounded,
                            size: 22,
                            color: Palette.muted,
                          ),
                        ),
                ),
                onChanged: _edited,
              ),
              const SizedBox(height: 12),
            ],
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Palette.highlight,
                      foregroundColor: Palette.accentDeep,
                      disabledBackgroundColor: Palette.soft,
                    ),
                    onPressed: locked ? null : _capture,
                    icon: _scanning
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.photo_camera_outlined, size: 20),
                    label: Text(_scanning ? '글자를 읽고 있어요' : '표지판 촬영'),
                  ),
                ),
                if (NativeBridge.supportsOcr) ...[
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: '앨범에서 선택',
                    onPressed: locked ? null : () => _capture(gallery: true),
                    style: IconButton.styleFrom(
                      backgroundColor: Palette.soft,
                      fixedSize: const Size(52, 52),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    icon: const Icon(Icons.photo_library_outlined, size: 22),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 16),
            if (_ocrNotice != null) StatusNotice(_ocrNotice!),
            if (!_structured && _lines.length > 1)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final line in _lines)
                    ChoiceChip(
                      label: Text(line, overflow: TextOverflow.ellipsis),
                      selected: held.containsKey(line),
                      onSelected: locked ? null : (_) => _toggleLine(line),
                    ),
                ],
              )
            else if (!_structured && recent.isNotEmpty && _offersRecent) ...[
              const Text(
                '최근에 주차한 곳',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Palette.muted,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final place in recent)
                    ChoiceChip(
                      label: Text(place, overflow: TextOverflow.ellipsis),
                      selected: _location.text.trim() == place,
                      onSelected: locked ? null : (_) => _pickRecent(place),
                    ),
                ],
              ),
              const SizedBox(height: 4),
            ] else if (_structured && _recognizedText?.isNotEmpty == true)
              ExpansionTile(
                title: const Text('사진에서 읽은 글자'),
                tilePadding: EdgeInsets.zero,
                expandedAlignment: Alignment.centerLeft,
                children: [SelectableText(_recognizedText!)],
              ),
            // One row: how to write the place, and (by floor) how to choose it.
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  icon: Icon(
                    _structured ? Icons.edit_outlined : Icons.grid_view_rounded,
                    size: 18,
                  ),
                  label: Text(_structured ? '위치 한 줄로 입력' : '층·구역으로 입력'),
                  onPressed: locked
                      ? null
                      : () {
                          FocusManager.instance.primaryFocus?.unfocus();
                          setState(() {
                            _structured = !_structured;
                            _error = null;
                            _ocrNotice = null;
                          });
                        },
                ),
                if (_structured)
                  TextButton(
                    onPressed: locked
                        ? null
                        : () {
                            FocusManager.instance.primaryFocus?.unfocus();
                            setState(() => _directInput = !_directInput);
                          },
                    child: Text(_directInput ? '목록에서 선택' : '직접 입력'),
                  ),
              ],
            ),
            if (_structured) ...[
              if (_directInput) ...[
                _labelField('층수', _floor, locked),
                const SizedBox(height: 12),
                _labelField('구역', _zone, locked),
              ] else ...[
                _floorChoices(_options(vehicle?.floors ?? [], _floor.text)),
                const SizedBox(height: 16),
                _zoneChoices(_options(vehicle?.zones ?? [], _zone.text)),
              ],
              const SizedBox(height: 16),
              TextField(
                controller: _spot,
                maxLength: 20,
                enabled: !locked,
                // iPhone opens digits first and can still switch to letters.
                // Android's number pad cannot, so it keeps the text keyboard.
                keyboardType: Theme.of(context).platform == TargetPlatform.iOS
                    ? const TextInputType.numberWithOptions(signed: true)
                    : null,
                decoration: const InputDecoration(
                  labelText: '주차 번호 (선택)',
                  hintText: '예: 24',
                  counterText: '',
                ),
                onChanged: _edited,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _confirmation() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      if (_error != null) StatusNotice(_error!, error: true),
      BusyButton(
        label: widget.controller.isDemo ? '체험 기록 저장' : '주차 기록 저장',
        busy: _busy,
        onPressed: _scanning ? null : _save,
        icon: Icons.check_rounded,
      ),
      if (widget.controller.isDemo) ...[
        const SizedBox(height: 8),
        Text(
          '이 기기에만 저장돼요.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    ],
  );

  String get _spaced =>
      ' ${_location.text.trim().replaceAll(RegExp(r'\s+'), ' ')} ';

  bool _hasLine(String line) => _spaced.contains(' $line ');

  /// The offered lines the field holds and where. Longest first, so 구역
  /// inside "A 구역" is not counted as a line of its own.
  Map<String, int> _held() {
    var text = _spaced;
    final held = <String, int>{};
    for (final line in [
      ..._lines,
    ]..sort((a, b) => b.length.compareTo(a.length))) {
      final at = text.indexOf(' $line ');
      if (at < 0) continue;
      held[line] = at;
      text = text.replaceRange(
        at + 1,
        at + 1 + line.length,
        '\u0000' * line.length,
      );
    }
    return held;
  }

  /// Places this family already wrote, newest first: most days the car goes
  /// back to one of them.
  List<String> _recent() {
    final seen = <String>{};
    return [
      for (final record in widget.controller.records)
        if (record.locationLabel.isNotEmpty && seen.add(record.locationLabel))
          record.locationLabel,
    ].take(4).toList();
  }

  /// Only while nothing was written: a tap must never replace typed words.
  bool get _offersRecent => _picked || _location.text.trim().isEmpty;

  void _pickRecent(String place) {
    HapticFeedback.selectionClick();
    setState(() {
      _picked = _location.text.trim() != place;
      _location.text = _picked ? place : '';
      _error = null;
    });
  }

  void _toggleLine(String line) {
    HapticFeedback.selectionClick();
    final at = _held()[line];
    _location.text =
        (at == null
                ? '$_spaced$line'
                : _spaced.replaceRange(at, at + line.length + 1, ''))
            .trim();
    _edited('');
  }

  void _edited(String _) {
    setState(() {
      // An emptied one-line form has nothing left to lose on closing.
      // A read photo and anything typed by floor are still a draft.
      _dirty =
          _structured ||
          _lines.isNotEmpty ||
          [
            _location,
            _floor,
            _zone,
            _spot,
          ].any((c) => c.text.trim().isNotEmpty);
      _picked = false;
      _error = null;
    });
  }

  List<String> _options(List<String> presets, String current) {
    return current.trim().isEmpty || presets.contains(current)
        ? presets
        : [...presets, current];
  }

  Widget _labelField(
    String label,
    TextEditingController controller,
    bool locked,
  ) {
    return TextField(
      controller: controller,
      enabled: !locked,
      maxLength: 20,
      decoration: InputDecoration(labelText: label, counterText: ''),
      onChanged: _edited,
    );
  }

  void _selectFloor(String value) {
    if (value != _floor.text) HapticFeedback.selectionClick();
    setState(() {
      _floor.text = value;
      _error = null;
    });
  }

  void _selectZone(String value) {
    if (value != _zone.text) HapticFeedback.selectionClick();
    setState(() {
      _zone.text = value;
      _error = null;
    });
  }

  Widget _floorChoices(List<String> options) {
    final ground = options
        .where((value) => RegExp(r'^F[1-9]\d*$').hasMatch(value))
        .toList();
    final basement = options
        .where((value) => RegExp(r'^B[1-9]\d*$').hasMatch(value))
        .toList();
    final other = options
        .where((value) => !ground.contains(value) && !basement.contains(value))
        .toList();
    final groups = <(String, List<String>, int)>[
      // Apartment garages are mostly underground: those floors come first.
      if (basement.isNotEmpty) ('지하', basement, 5),
      if (ground.isNotEmpty) ('지상', ground, 5),
      if (other.isNotEmpty) ('기타 층', other, 1),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < groups.length; index++) ...[
          if (index > 0) const SizedBox(height: 16),
          Text(
            groups[index].$1,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 6),
          _choiceRows(
            groups[index].$2,
            groups[index].$3,
            _floor.text,
            _selectFloor,
          ),
        ],
      ],
    );
  }

  Widget _zoneChoices(List<String> options) {
    final latin = options
        .where((value) => RegExp(r'^[A-Z]$').hasMatch(value))
        .toList();
    final korean = options
        .where((value) => RegExp(r'^[가-힣]$').hasMatch(value))
        .toList();
    final other = options
        .where((value) => !latin.contains(value) && !korean.contains(value))
        .toList();
    final groups = [
      if (latin.isNotEmpty) (latin, 6),
      if (korean.isNotEmpty) (korean, 6),
      if (other.isNotEmpty) (other, 1),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          '구역',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            height: 1.3,
          ),
        ),
        const SizedBox(height: 6),
        for (var index = 0; index < groups.length; index++) ...[
          if (index > 0) const SizedBox(height: 8),
          _choiceRows(
            groups[index].$1,
            groups[index].$2,
            _zone.text,
            _selectZone,
          ),
        ],
      ],
    );
  }

  Widget _choiceRows(
    List<String> options,
    int columns,
    String? selected,
    ValueChanged<String> changed,
  ) {
    // Default short labels use fixed rows. Preserve custom apartment labels
    // with a full-width choice instead of wrapping their text across lines.
    final count = options.any((value) => value.runes.length > 3) ? 1 : columns;
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 4.0;
        final width = (constraints.maxWidth - gap * (count - 1)) / count;
        return Column(
          children: [
            for (var offset = 0; offset < options.length; offset += count) ...[
              if (offset > 0) const SizedBox(height: 8),
              Row(
                children: [
                  for (
                    var index = offset;
                    index < options.length && index < offset + count;
                    index++
                  ) ...[
                    if (index > offset) const SizedBox(width: gap),
                    SizedBox(
                      width: width,
                      height: 48,
                      child: MediaQuery.withClampedTextScaling(
                        maxScaleFactor: headlineMaxTextScale,
                        child: ChoiceChip(
                          label: SizedBox(
                            width: double.infinity,
                            child: Text(
                              options[index],
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 15, height: 1.2),
                            ),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 8,
                          ),
                          labelPadding: EdgeInsets.zero,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          selected: selected == options[index],
                          onSelected: _busy || _scanning
                              ? null
                              : (_) => changed(options[index]),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}
