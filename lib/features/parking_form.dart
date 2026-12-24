import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../app/theme.dart';
import '../core/app_controller.dart';
import '../core/models.dart';
import '../core/native_bridge.dart';
import '../core/repository.dart';
import '../shared/components.dart';

/// Whether a record was saved.
Future<bool> openParkingForm(
  BuildContext context,
  AppController controller, {
  bool camera = false,
}) async =>
    await showSheetDialog<bool>(
      context,
      builder: (_) =>
          ParkingForm(controller: controller, startWithCamera: camera),
    ) ??
    false;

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
  // The same for the floor, zone and number.
  bool _pickedParts = false;
  // The lines the photos put in the field, and the last photo itself.
  List<String> _fromPhoto = [];
  Uint8List? _photo;
  int _shots = 0;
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
      // Shown beside what was read, so it can be checked against the sign.
      // It arrives on its own: reading the file never holds back the result.
      final shot = ++_shots;
      _photo = null;
      photo.readAsBytes().then((bytes) {
        if (mounted && shot == _shots) setState(() => _photo = bytes);
      }, onError: (Object _) {});
      if (!_structured) {
        setState(() {
          _recognizedText = text;
          if (sign.picked.isEmpty) {
            _lines = {..._held().keys, ...sign.ranked}.take(6).toList();
            _ocrNotice = sign.ranked.isEmpty
                ? '글자를 읽지 못했어요. 다시 찍거나 위치를 입력해 주세요.'
                : '위치 표지판을 찾지 못했어요. 아래에서 고르거나 직접 입력해 주세요.';
            return;
          }
          // A place picked from history gives way to the sign in the photo.
          if (_picked) _location.clear();
          _picked = false;
          final before = parseParkingText(
            _location.text,
            floors: vehicle.floors,
            zones: vehicle.zones,
          );
          final after = parseParkingText(
            sign.picked.join(' '),
            floors: vehicle.floors,
            zones: vehicle.zones,
          );
          bool floorOnly(OcrSuggestion read) =>
              read.floor != null && read.zone == null && read.spot == null;
          // The floor can be on one sign and the bay on another: those two
          // photos add up. Any other second photo is a retake of the first.
          // Two floors in one read (B2 beside F13) leave the read as a whole
          // without a floor, so each line is asked.
          bool namesFloor(Iterable<String> lines) => lines.any(
            (line) =>
                parseParkingText(
                  line,
                  floors: vehicle.floors,
                  zones: vehicle.zones,
                ).floor !=
                null,
          );
          final floorFirst =
              _fromPhoto.isNotEmpty &&
              floorOnly(before) &&
              after.floor == null &&
              !namesFloor(sign.picked);
          final floorLast =
              _fromPhoto.isNotEmpty &&
              before.floor == null &&
              !namesFloor(_fromPhoto) &&
              floorOnly(after);
          if (!floorFirst && !floorLast) {
            _location.text = _without(_fromPhoto);
            _fromPhoto = [];
          }
          final added = sign.picked.where((line) => !_hasLine(line)).toList();
          final written = _location.text.trim();
          _location.text = [
            if (floorLast) ...added,
            if (written.isNotEmpty) written,
            if (!floorLast) ...added,
          ].join(' ');
          _fromPhoto = [..._fromPhoto, ...sign.picked];
          // The chosen lines lead so a wrong guess is one tap from the right
          // one; lines of an earlier photo stay within reach behind them.
          // Notices were told apart from the sign, so they are left out.
          _lines = {
            ...sign.picked,
            ..._held().keys,
            ...sign.ranked.where((line) => !sign.notices.contains(line)),
            ..._lines.where((line) => !sign.notices.contains(line)),
          }.take(6).toList();
          _dirty = true;
          _ocrNotice = _lines.length > 1
              ? '사진에서 읽은 위치예요. 다르면 아래에서 골라 주세요.'
              : '사진에서 읽은 위치예요. 확인하고 저장해 주세요.';
        });
        return;
      }
      // Notices and number plates would read as a second zone or floor.
      final chosen = parseParkingText(
        sign.picked.join('\n'),
        floors: vehicle.floors,
        zones: vehicle.zones,
      );
      // The floor is often on its own sign in a corner of the frame: what
      // the chosen lines leave open is filled from the other signs.
      final others = parseParkingText(
        sign.ranked.where((line) => !sign.notices.contains(line)).join('\n'),
        floors: vehicle.floors,
        zones: vehicle.zones,
      );
      final suggestion = OcrSuggestion(
        floor: chosen.floor ?? others.floor,
        zone: chosen.zone ?? others.zone,
        spot: chosen.spot ?? others.spot,
        rawText: text,
      );
      setState(() {
        _directInput = true;
        _recognizedText = text.trim();
        if (suggestion.found) {
          // A place picked from history gives way to the sign as a whole.
          if (_pickedParts) {
            for (final part in [_floor, _zone, _spot]) {
              part.clear();
            }
            _pickedParts = false;
          }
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
          cancel: '계속 입력',
          prefersCancel: true,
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
      Navigator.pop(context, true);
      showMessage(
        context,
        widget.controller.isDemo
            ? '체험 기록을 이 기기에 저장했어요.'
            : '${record.position}에 주차 기록을 저장했어요.',
      );
    } on TimeoutException {
      // The request may still have arrived; a prompt retry reuses its key.
      if (mounted) {
        setState(
          () => _error = '저장됐는지 확인하지 못했어요. 입력한 내용은 그대로 있어요. 다시 저장해 주세요.',
        );
      }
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
                  hintText: '예: 103동 P-27',
                  hintStyle: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w400,
                    letterSpacing: -.3,
                    color: Palette.muted,
                  ),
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
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Palette.highlight,
                      foregroundColor: Palette.accentDeep,
                      // Progress stays readable while the photo is read.
                      disabledBackgroundColor: _scanning
                          ? Palette.highlight
                          : null,
                      disabledForegroundColor: _scanning
                          ? Palette.accentDeep
                          : null,
                    ),
                    onPressed: locked ? null : _capture,
                    // A button with an icon closes its gap as text grows.
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_scanning)
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        else
                          const Icon(Icons.photo_camera_outlined, size: 20),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(_scanning ? '글자를 읽고 있어요' : '표지판 촬영'),
                        ),
                      ],
                    ),
                  ),
                ),
                if (NativeBridge.supportsOcr) ...[
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: '앨범에서 선택',
                    onPressed: locked ? null : () => _capture(gallery: true),
                    style: IconButton.styleFrom(
                      backgroundColor: Palette.soft,
                      disabledBackgroundColor: Palette.disabled,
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
            if (_ocrNotice != null)
              _photo == null
                  ? StatusNotice(_ocrNotice!)
                  : _PhotoNotice(_ocrNotice!, photo: _photo!),
            if (!_structured &&
                (_lines.length > 1 ||
                    _lines.length == 1 && !held.containsKey(_lines.single)))
              _PlaceChoices(
                _lines,
                selected: held.containsKey,
                onTap: locked ? null : _toggleLine,
              )
            else if (recent.isNotEmpty && _offersRecent) ...[
              // The floors and zones below need the height of a visible label.
              if (!_structured) ...[
                Text('최근에 주차한 곳', style: _groupLabel),
                const SizedBox(height: 8),
              ],
              Semantics(
                container: _structured,
                explicitChildNodes: _structured,
                label: _structured ? '최근에 주차한 곳' : null,
                child: _PlaceChoices(
                  recent.keys.toList(),
                  selected: (place) => _structured
                      ? _holds(recent[place]!)
                      : _location.text.trim() == place,
                  onTap: locked
                      ? null
                      : (place) => _structured
                            ? _pickParts(recent[place]!)
                            : _pickRecent(place),
                ),
              ),
              const SizedBox(height: 4),
            ] else if (_structured && _recognizedText?.isNotEmpty == true)
              ExpansionTile(
                title: Text('사진에서 읽은 글자', style: _groupLabel),
                tilePadding: EdgeInsets.zero,
                expandedAlignment: Alignment.centerLeft,
                children: [SelectableText(_recognizedText!)],
              ),
            // One row: how to write the place, and (by floor) how to choose it.
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  style: _linkStyle,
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
                    style: _linkStyle,
                    onPressed: locked
                        ? null
                        : () {
                            FocusManager.instance.primaryFocus?.unfocus();
                            setState(() => _directInput = !_directInput);
                          },
                    child: Text(_directInput ? '목록에서 선택' : '층·구역 직접 쓰기'),
                  ),
              ],
            ),
            if (_structured) ...[
              if (_directInput) ...[
                _labelField('층수', '예: B2', _floor, locked),
                const SizedBox(height: 12),
                _labelField('구역', '예: C', _zone, locked),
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

  /// The field without [lines], longest first as in [_held].
  String _without(List<String> lines) {
    var text = _spaced;
    for (final line in [...lines]..sort((a, b) => b.length - a.length)) {
      final at = text.indexOf(' $line ');
      if (at >= 0) text = text.replaceRange(at, at + line.length + 1, '');
    }
    return text.trim();
  }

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
  ///
  /// A written line cannot be split into floor and zone for sure, so by floor
  /// only places saved that way are offered.
  Map<String, ParkingRecord> _recent() {
    final seen = <String>{};
    return Map.fromEntries(
      [
        for (final record in widget.controller.records)
          if (!_structured || record.locationLabel.isEmpty)
            MapEntry(record.position.replaceAll(' · ', ' '), record),
      ].where((place) => seen.add(_samePlace(place.key))).take(4),
    );
  }

  /// B2 C24 and B2 C구역 24번 are one place written two ways.
  static String _samePlace(String text) => text
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'구역( (?=\d)|(?=\d|$))'), '')
      .replaceAll(RegExp(r'(?<=\d)번(?= |$)'), '');

  /// Only while nothing was written: a tap must never replace typed words.
  /// Floor and zone buttons keep the places, so nothing moves under a finger.
  /// What a photo said comes before them, for typing it over by hand.
  bool get _offersRecent => _structured
      ? !_dirty && _recognizedText?.isNotEmpty != true
      : _picked || _location.text.trim().isEmpty;

  bool _holds(ParkingRecord place) =>
      _floor.text == place.floor &&
      _zone.text == place.zone &&
      _spot.text == place.spot;

  void _pickParts(ParkingRecord place) {
    HapticFeedback.selectionClick();
    setState(() {
      _pickedParts = !_holds(place);
      _floor.text = _pickedParts ? place.floor : '';
      _zone.text = _pickedParts ? place.zone : '';
      _spot.text = _pickedParts ? place.spot : '';
      _error = null;
    });
  }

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
    // A line taken from a photo is the photo's, and goes with a retake.
    if (at == null) _fromPhoto = [..._fromPhoto, line];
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
      _picked = _pickedParts = false;
      _error = null;
      // What was edited away is no longer the photo's to replace.
      _fromPhoto = _fromPhoto.where(_hasLine).toList();
    });
  }

  List<String> _options(List<String> presets, String current) {
    return current.trim().isEmpty || presets.contains(current)
        ? presets
        : [...presets, current];
  }

  Widget _labelField(
    String label,
    String hint,
    TextEditingController controller,
    bool locked,
  ) {
    return TextField(
      controller: controller,
      enabled: !locked,
      maxLength: 20,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        counterText: '',
      ),
      onChanged: _edited,
    );
  }

  void _selectFloor(String value) {
    if (value != _floor.text) HapticFeedback.selectionClick();
    setState(() {
      _floor.text = value;
      _pickedParts = false;
      _error = null;
    });
  }

  void _selectZone(String value) {
    if (value != _zone.text) HapticFeedback.selectionClick();
    setState(() {
      _zone.text = value;
      _pickedParts = false;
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
          Text(groups[index].$1, style: _groupLabel),
          const SizedBox(height: 4),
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
        Text('구역', style: _groupLabel),
        const SizedBox(height: 4),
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
    final wanted = options.any((value) => value.runes.length > 3) ? 1 : columns;
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 4.0;
        // Six across drop under the 48px target on the narrowest phones.
        final count = wanted == 6 && constraints.maxWidth < 308 ? 3 : wanted;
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
                          // The label is as tall as the target, so the fill
                          // is too.
                          label: SizedBox(
                            height: 48,
                            child: Center(
                              child: SizedBox(
                                width: double.infinity,
                                child: Text(
                                  options[index],
                                  maxLines: 1,
                                  softWrap: false,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(height: 1.2),
                                ),
                              ),
                            ),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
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

final _groupLabel = AppText.caption.copyWith(fontWeight: FontWeight.w700);

/// The links between the two ways to write a place start at the sheet gutter.
final _linkStyle = TextButton.styleFrom(
  padding: const EdgeInsets.symmetric(horizontal: 4),
);

/// Written places to choose from. One that fits on a line is a chip; a chip
/// does not grow with its text, so a longer one takes a row of its own and is
/// shown whole.
class _PlaceChoices extends StatelessWidget {
  const _PlaceChoices(
    this.places, {
    required this.selected,
    required this.onTap,
  });
  final List<String> places;
  final bool Function(String place) selected;
  final ValueChanged<String>? onTap;

  // What a chip adds around its label on both sides.
  static const _chipInsets = 48.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final style = Theme.of(context).chipTheme.labelStyle!;
      bool fits(String place) {
        final painter = TextPainter(
          text: TextSpan(text: place, style: style),
          textDirection: TextDirection.ltr,
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        )..layout();
        final width = painter.width;
        painter.dispose();
        return width + _chipInsets <= constraints.maxWidth;
      }

      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final place in places)
            if (fits(place))
              ChoiceChip(
                label: Text(place),
                selected: selected(place),
                onSelected: onTap == null ? null : (_) => onTap!(place),
              )
            else
              _row(place, style),
        ],
      );
    },
  );

  Widget _row(String place, TextStyle style) {
    final chosen = selected(place);
    return Semantics(
      container: true,
      button: true,
      selected: chosen,
      enabled: onTap != null,
      child: Material(
        color: chosen ? Palette.ink : Palette.soft,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap == null ? null : () => onTap!(place),
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: KeepAllText(
              place,
              style: style.copyWith(color: chosen ? Colors.white : Palette.ink),
            ),
          ),
        ),
      ),
    );
  }
}

/// What the photo was read as, beside the photo: the sign can be checked
/// against it without going back to the camera.
class _PhotoNotice extends StatelessWidget {
  const _PhotoNotice(this.text, {required this.photo});
  final String text;
  final Uint8List photo;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 16),
    padding: const EdgeInsets.fromLTRB(10, 10, 16, 10),
    decoration: BoxDecoration(
      color: Palette.info,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      children: [
        Semantics(
          button: true,
          label: '촬영한 사진 크게 보기',
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => showDialog<void>(
              context: context,
              builder: (_) => _PhotoViewer(photo),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Stack(
                alignment: Alignment.bottomRight,
                children: [
                  Image.memory(
                    photo,
                    width: 64,
                    height: 64,
                    fit: BoxFit.cover,
                    cacheWidth: 256,
                    gaplessPlayback: true,
                    excludeFromSemantics: true,
                    errorBuilder: (_, _, _) => const SizedBox(
                      width: 64,
                      height: 64,
                      child: ColoredBox(
                        color: Palette.highlight,
                        child: Icon(Icons.photo_outlined, color: Palette.ink),
                      ),
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.all(4),
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: Palette.ink.withValues(alpha: .72),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Icon(
                      Icons.zoom_in_rounded,
                      size: 14,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: KeepAllText(
            text,
            style: AppText.caption.copyWith(color: Palette.ink),
          ),
        ),
      ],
    ),
  );
}

class _PhotoViewer extends StatelessWidget {
  const _PhotoViewer(this.photo);
  final Uint8List photo;

  @override
  Widget build(BuildContext context) => Dialog.fullscreen(
    backgroundColor: Colors.black,
    child: SafeArea(
      child: Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              maxScale: 6,
              child: Center(
                child: Image.memory(
                  photo,
                  fit: BoxFit.contain,
                  semanticLabel: '촬영한 표지판 사진',
                ),
              ),
            ),
          ),
          Positioned(
            top: 8,
            right: 12,
            child: IconButton(
              tooltip: '사진 닫기',
              onPressed: () => Navigator.pop(context),
              style: IconButton.styleFrom(
                backgroundColor: Colors.white.withValues(alpha: .16),
                foregroundColor: Colors.white,
                fixedSize: const Size(48, 48),
              ),
              icon: const Icon(Icons.close_rounded, size: 22),
            ),
          ),
        ],
      ),
    ),
  );
}
