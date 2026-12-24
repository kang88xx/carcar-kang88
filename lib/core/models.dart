import 'dart:math' show max, min, sqrt;

import 'package:flutter/material.dart';

const defaultFloors = [
  'F1',
  'F2',
  'F3',
  'F4',
  'F5',
  'B1',
  'B2',
  'B3',
  'B4',
  'B5',
];
const defaultZones = [
  'A',
  'B',
  'C',
  'D',
  'E',
  'F',
  '가',
  '나',
  '다',
  '라',
  '마',
  '바',
];
const vehicleColors = <String, Color>{
  'car_blue': Color(0xFF577AA4),
  'car_black': Color(0xFF343B39),
  'car_white': Color(0xFFB3BBB5),
  'car_gold': Color(0xFFC8A35B),
  'car_mint': Color(0xFF669E84),
  'car_purple': Color(0xFF9985B4),
  'car_red': Color(0xFFC77669),
  'car_gray': Color(0xFF8C9297),
};

class Vehicle {
  const Vehicle({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.plate,
    required this.apartment,
    this.icon = 'car_mint',
    this.floors = defaultFloors,
    this.zones = defaultZones,
    this.latestId,
  });
  final String id, ownerId, name, plate, apartment, icon;
  final List<String> floors, zones;
  final String? latestId;
  factory Vehicle.fromJson(Map<String, dynamic> json) {
    final apartment = json['apartments'] as Map<String, dynamic>? ?? {};
    return Vehicle(
      id: json['id'] as String,
      ownerId: json['owner_id'] as String,
      name: json['nickname'] as String,
      plate: json['plate_number'] as String,
      apartment: apartment['name'] as String? ?? '',
      icon: json['icon_id'] as String? ?? 'car_mint',
      latestId: json['latest_parking_record_id'] as String?,
      floors: List<String>.from(
        apartment['allowed_floors'] as List? ?? defaultFloors,
      ),
      zones: List<String>.from(
        apartment['allowed_zones'] as List? ?? defaultZones,
      ),
    );
  }
  Map<String, dynamic> toJson() => {
    'id': id,
    'owner_id': ownerId,
    'nickname': name,
    'plate_number': plate,
    'icon_id': icon,
    'latest_parking_record_id': latestId,
    'apartments': {
      'name': apartment,
      'allowed_floors': floors,
      'allowed_zones': zones,
    },
  };
  Vehicle copyWith({
    String? icon,
    String? latestId,
    String? apartment,
    List<String>? floors,
    List<String>? zones,
  }) => Vehicle(
    id: id,
    ownerId: ownerId,
    name: name,
    plate: plate,
    apartment: apartment ?? this.apartment,
    icon: icon ?? this.icon,
    latestId: latestId ?? this.latestId,
    floors: floors ?? this.floors,
    zones: zones ?? this.zones,
  );
}

class ParkingRecord {
  const ParkingRecord({
    required this.id,
    required this.vehicleId,
    this.floor = '',
    this.zone = '',
    this.locationLabel = '',
    required this.spot,
    required this.note,
    required this.createdBy,
    required this.createdAt,
  });
  final String id, vehicleId, floor, zone, spot, note, createdBy, locationLabel;
  final DateTime createdAt;
  String? get floorForIcon {
    if (locationLabel.isEmpty) return floor;
    var text = _normalizeParkingText(locationLabel);
    // Comparisons, uncertain statements and numeric ranges are unsafe on a
    // launcher icon where there is no space to show their context.
    if (RegExp(
      r'[?~∼↔→]|아님|아닌|아니|말고|제외|대신|사이|'
      r'\d\s*(?:층|F)?\s*[-/,]\s*\d{1,2}\s*(?:층|F)',
    ).hasMatch(text)) {
      return null;
    }
    // Korean particles can join two different floors into one written word.
    text = text.replaceAllMapped(
      RegExp(r'([0-9층F])(?:이랑|에서|부터|까지|와|과|랑|은|는|에|의)(?=\s|[BF0-9]|지하|지상|$)'),
      (match) => '${match[1]} ',
    );
    // A pillar or row code such as “기둥 B2” is not evidence of a floor.
    final explicitCode = RegExp(
      r'(?:기둥|열|번호|구역)\s*[:#-]?\s*[BF]\s*-?\s*\d{1,2}(?![A-Z0-9])|'
      r'[BF]\s*-?\s*\d{1,2}\s*(?:기둥|번|열|구역)|[BF]\d{1,2}[-/]\d+',
    );
    return parseParkingText(text.replaceAll(explicitCode, ' ')).floor;
  }

  String get position => locationLabel.isNotEmpty
      ? locationLabel
      : '$floor · ${zoneLabel(zone)}${spot.isEmpty ? '' : ' · ${spotLabel(spot)}'}';
  factory ParkingRecord.fromJson(Map<String, dynamic> json) {
    final label = json['location_label'] as String? ?? '';
    return ParkingRecord(
      id: json['id'] as String,
      vehicleId: json['vehicle_id'] as String,
      locationLabel: label,
      // Older apps display free-form labels through the floor field.
      floor: label.isEmpty ? json['floor'] as String : '',
      zone: json['zone'] as String,
      spot: json['spot'] as String? ?? '',
      note: json['note'] as String? ?? '',
      createdBy: json['created_by'] as String? ?? '',
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
    );
  }
  Map<String, dynamic> toJson() => {
    'id': id,
    'vehicle_id': vehicleId,
    'location_label': locationLabel,
    'floor': locationLabel.isNotEmpty ? locationLabel : floor,
    'zone': zone,
    'spot': spot,
    'note': note,
    'created_by': createdBy,
    'created_at': createdAt.toUtc().toIso8601String(),
  };
}

class FamilyMember {
  const FamilyMember({
    required this.id,
    required this.name,
    required this.owner,
  });
  final String id, name;
  final bool owner;
  factory FamilyMember.fromJson(Map<String, dynamic> json) => FamilyMember(
    id: json['user_id'] as String,
    name: (json['nickname'] as String?)?.trim().isNotEmpty == true
        ? json['nickname'] as String
        : '가족',
    owner: json['role'] == 'owner',
  );
}

const maxLocationLabelLength = 80;

class ParkingDraft {
  const ParkingDraft({
    this.floor = '',
    this.zone = '',
    this.locationLabel = '',
    this.spot = '',
    this.note = '',
  });
  final String floor, zone, spot, note, locationLabel;
  String get fingerprint =>
      '$locationLabel\u0000$floor\u0000$zone\u0000$spot\u0000$note';
  String? validate() {
    if (locationLabel.isNotEmpty) {
      if (floor.isNotEmpty ||
          zone.isNotEmpty ||
          spot.isNotEmpty ||
          note.isNotEmpty) {
        return '주차 위치를 한 줄로 입력해 주세요.';
      }
      if (locationLabel.trim() != locationLabel ||
          locationLabel.runes.length > maxLocationLabelLength ||
          RegExp(r'[\x00-\x1f\x7f-\x9f\u2028\u2029]').hasMatch(locationLabel)) {
        return '주차 위치는 한 줄로 $maxLocationLabelLength자까지 입력해 주세요.';
      }
      return null;
    }
    if (floor.trim().isEmpty) return '층수를 선택해 주세요.';
    if (zone.trim().isEmpty) return '구역을 선택해 주세요.';
    for (final label in [floor, zone]) {
      if (label.runes.length > 20 ||
          label != label.trim() ||
          RegExp(r'[\x00-\x1f\x7f-\x9f\u2028\u2029]').hasMatch(label)) {
        return '층수와 구역은 앞뒤 공백 없이 한 줄로 20자까지 입력해 주세요.';
      }
    }
    if (spot.runes.length > 20) return '주차 번호는 20자까지 입력할 수 있어요.';
    if (note.runes.length > 500) return '메모는 500자까지 입력할 수 있어요.';
    return null;
  }
}

class OcrSuggestion {
  const OcrSuggestion({
    this.floor,
    this.zone,
    this.spot,
    required this.rawText,
  });
  final String? floor, zone, spot;
  final String rawText;
  bool get found => floor != null || zone != null || spot != null;
}

String _normalizeParkingText(String text) => text
    .replaceAllMapped(
      RegExp(r'[！-～]'),
      (m) => String.fromCharCode(m[0]!.codeUnitAt(0) - 0xfee0),
    )
    .replaceAll('　', ' ')
    .toUpperCase()
    .replaceAll(RegExp('[–—−]'), '-');

OcrSuggestion parseParkingText(
  String text, {
  List<String> floors = defaultFloors,
  List<String> zones = defaultZones,
}) {
  var remaining = _normalizeParkingText(text);
  final floorCandidates = <String>{};
  final zoneCandidates = <String>{};
  final spots = <String>{};

  // Explicit word edges also work beside Korean, unlike ASCII word boundaries.
  final wordCharacter = RegExp(r'[A-Z0-9가-힣]');
  void consume(String pattern, void Function(Match) collect) {
    remaining = remaining.replaceAllMapped(
      RegExp('(?:$pattern)(?![A-Z0-9가-힣])'),
      (match) {
        if (match.start > 0 &&
            wordCharacter.hasMatch(remaining[match.start - 1])) {
          return match[0]!;
        }
        collect(match);
        return ' ';
      },
    );
  }

  // Match custom labels first, longest first so a shorter preset cannot
  // consume part of a configured name. Preserve the apartment's spelling.
  List<String> longestFirst(List<String> options) =>
      options.where((s) => s.isNotEmpty).toList()
        ..sort((a, b) => b.length.compareTo(a.length));
  void addZone(String value) {
    zoneCandidates.add(
      zones.firstWhere(
        (zone) => zone.toUpperCase() == value,
        orElse: () => value,
      ),
    );
  }

  for (final zone in longestFirst(zones)) {
    if (zone.endsWith('구역')) {
      consume(
        RegExp.escape(zone.toUpperCase()),
        (_) => zoneCandidates.add(zone),
      );
    }
  }
  consume(r'([A-Z0-9가-힣]{1,20})[ \t]*구역', (m) => addZone(m[1]!));
  consume(r'(?:ZONE|구역)[ \t:-]+([A-Z0-9가-힣]{1,20})', (m) => addZone(m[1]!));
  for (final floor in longestFirst(floors)) {
    consume(
      RegExp.escape(floor.toUpperCase()),
      (_) => floorCandidates.add(floor),
    );
  }
  consume('옥상', (_) => floorCandidates.add('옥상'));
  consume(r'(지하|지상|B|F)[ \t]*-?[ \t]*(\d{1,2})(?:[ \t]*층|F)?', (m) {
    final prefix = m[1] == '지하' || m[1] == 'B' ? 'B' : 'F';
    floorCandidates.add('$prefix${int.parse(m[2]!)}');
  });
  consume(r'(\d{1,2})[ \t]*(?:층|F)', (m) {
    floorCandidates.add('F${int.parse(m[1]!)}');
  });
  consume(r'(?:번호|NO\.?)[ \t]*[:#-]?[ \t]*(\d{1,5})(?:번)?', (m) {
    spots.add(m[1]!);
  });

  // Treat a configured code such as C24 as one zone before trying to
  // interpret that same code as an abbreviated zone and spot.
  final zoneWithNumber = RegExp(r'\d');
  for (final zone in longestFirst(zones).where(zoneWithNumber.hasMatch)) {
    consume(RegExp.escape(zone.toUpperCase()), (_) => zoneCandidates.add(zone));
  }
  consume(r'([A-Z]{1,3}|[가-힣])[ \t]*[-:]?[ \t]*(\d{1,5})(?:번)?', (m) {
    addZone(m[1]!);
    spots.add(m[2]!);
  });
  for (final zone in longestFirst(zones)) {
    consume(RegExp.escape(zone.toUpperCase()), (_) => zoneCandidates.add(zone));
  }
  consume(r'([A-Z])', (m) => addZone(m[1]!));
  consume(r'(\d{1,5})번', (m) => spots.add(m[1]!));
  // Isolated short labels and numbers are common when OCR splits the sign
  // into lines. Require corroborating context for either kind of bare label.
  final lines = remaining.split('\n').map((line) => line.trim()).toList();
  final bareSpot = RegExp(r'^\d{1,5}$');
  final numbers = lines.where(bareSpot.hasMatch).toList();
  if (floorCandidates.isNotEmpty || spots.isNotEmpty || numbers.isNotEmpty) {
    final bareZone = RegExp(r'^(?:[A-Z]{2}|[가-힣])$');
    const signs = {'IN', 'UP', 'NO', '상', '하', '층', '번'};
    for (final label in lines.where(bareZone.hasMatch)) {
      if (!signs.contains(label)) addZone(label);
    }
  }
  if (zoneCandidates.length == 1) spots.addAll(numbers);
  return OcrSuggestion(
    floor: floorCandidates.length == 1 ? floorCandidates.single : null,
    zone: zoneCandidates.length == 1 ? zoneCandidates.single : null,
    spot: spots.length == 1 && zoneCandidates.length <= 1 ? spots.single : null,
    rawText: text,
  );
}

/// One line of text found in a photo. Its place is a fraction of the upright
/// photo, measured from the top-left corner.
class OcrLine {
  const OcrLine(
    this.text, {
    this.left = 0.5,
    this.top = 0.5,
    this.width = 0,
    this.height = 0,
  });
  factory OcrLine.fromMap(Map<Object?, Object?> map) {
    double at(String key, double missing) =>
        (map[key] as num?)?.toDouble() ?? missing;
    return OcrLine(
      (map['text'] as String? ?? '').trim().replaceAll(RegExp(r'\s+'), ' '),
      left: at('left', 0.5),
      top: at('top', 0.5),
      width: at('width', 0),
      height: at('height', 0),
    );
  }
  final String text;
  final double left, top, width, height;
}

/// A phone number or a measurement (제한높이 2.3m): printed all over a
/// garage and never where the car is.
final noticeLine = RegExp(r'\d\.\d|\d{3,4}-\d{4}');

// The syllables a Korean number plate can carry between its digits.
const _plateSyllables = '가나다라마거너더러머버서어저고노도로모보소오조구누두루무부수우주아바사자허하호배';

/// A car's number plate: the cars parked around the pillar are in the photo
/// as often as the pillar is.
final _plate = RegExp(
  '(?<![0-9])[0-9]{2,3} ?[$_plateSyllables] ?[0-9]{4}(?![0-9])',
);

/// A plate read as two lines (서울 52 above 가 1234, or 12가 above 3456),
/// once the two are written as one.
final _splitPlate = RegExp(
  '^(?:[가-힣]{2})?[0-9]{2,3}[$_plateSyllables][0-9]{4}\$',
);

/// A phone number written without hyphens: an area or mobile code, or a
/// 15xx, 16xx or 18xx service number.
final _phone = RegExp(
  r'(?<!\d)(?:0\d{1,2}[ -]?\d{3,4}|1[568]\d{2})[ -]?\d{4}(?!\d)',
);

/// Words that place the car beside something, and what is left of a notice
/// when it does name a place: a bay code, a building or a row.
final _beside = RegExp('옆|앞|뒤|근처|맞은편|건너편|방향|쪽');
final _placeLeft = RegExp(
  r'[A-Z]-?\d|\d-?[A-Z](?![A-Z])|\d{1,4} ?(?:동|호|층|번|열|라인)',
);

/// A date or a clock, as stamped on a photo or printed on a notice.
final _stamp = RegExp(r'\d{4} ?[./-] ?\d{1,2} ?[./-] ?\d{1,2}|\d{1,2}:\d{2}');

/// Wording of garage notices. A line that is nothing but these says what the
/// place is for, not where the car is. Longer phrases come first so 소방차 is
/// not left as 차.
const _noticeWords = [
  '장애인전용주차구역', '무인정산기', '국가유공자', '들어오는곳', '엘리베이터', '주차장내',
  '나가는곳', '일방통행', '진입금지', '주차금지', '정차금지', '출입금지', '관계자외', '관리사무소',
  '제한높이', '높이제한', '통과높이', '제한속도', '경차전용', '여성우선', '여성전용', '가족배려',
  '친환경차', '급속충전', '충전구역', '전용구역', '주차구역', '방화셔터', '셔틀버스', '사전정산',
  '분리수거', '비상구', '비상벨', '승강기', '계단실', '화장실', '장애인', '임산부', '전기차',
  '충전소', '소화전', '소화기', '소방차', '방화문', '촬영중', '녹화중', '월주차', '하역장',
  '재활용', '관리실', '과태료', '미끄럼', '출구', '입구', '비상', '계단', '경차', '여성',
  '충전', '소방', '금지', '정지', '서행', '촬영', '녹화', '금연', '정산', '전용', '우선',
  '문의', '견인', '요금', '무료', '주의', '위험', '경고', '안전', '만차', '이내', '이하',
  // Latin words only count on their own, not inside another word.
  'ENTRANCE', 'ELEVATOR', 'COMPACT', 'WAY OUT', 'EXIT', 'ELEV', 'SLOW', 'STOP',
  'CCTV', 'TEL', 'OUT', 'EV',
];

final _noticeWording = RegExp(
  [
    // A speed, a duration or a clearance goes with its number.
    r'\d+ ?KM(?: ?/ ?H)?(?![A-Z])',
    r'KM ?/ ?H',
    r'\d+ ?(?:시간|분)',
    for (final word in _noticeWords)
      RegExp('[A-Z]').hasMatch(word)
          ? '(?<![A-Z])${word.replaceAll(' ', ' ?')}(?![A-Z])'
          // A space inside a longer phrase is how a sign is often set
          // (경차 전용 구역). Two letters stay together, or 후문 의자 would
          // hold 문의.
          : word.length > 2
          ? word.split('').join(' ?')
          : word,
  ].join('|'),
);

/// What a parking garage paints on every wall, which is not a place in it.
const _bareNotices = {'P', '주차', '주차장', 'PARKING'};

/// Chooses what goes in the location field from everything a photo contains.
/// A pillar sign is usually the largest text near the middle of the frame. A
/// line written like parking notation, or like this car's earlier locations,
/// wins over an unfamiliar one up to twice its size. Number plates, phone
/// numbers, measurements and time stamps are never offered; notices (출구,
/// 경차전용, 전기차 충전구역) are offered last and never chosen.
/// [picked] is in reading order; [ranked] is every offered line, likeliest
/// first, and ends with the [notices].
({List<String> picked, List<String> ranked, List<String> notices}) readSign(
  List<OcrLine> lines, {
  List<String> floors = defaultFloors,
  List<String> zones = defaultZones,
  Iterable<String> history = const [],
}) {
  final gap = RegExp(r'\s+');
  final digit = RegExp(r'\d');
  // P-27 and Q-31 are the same kind of label; 출구 and 정문 are not.
  String shape(String token) =>
      token.replaceAll(RegExp(r'\d+'), '0').replaceAll(RegExp('[A-Z]+'), 'A');
  final seen = <String, int>{};
  for (final label in history) {
    final words = _normalizeParkingText(label).split(gap);
    // A label this long is a whole photo of text, not a sign's wording.
    if (words.length > 4) continue;
    final wording = {
      for (final token in words)
        if (RegExp('[A-Z0-9가-힣]').hasMatch(token)) ...[
          token,
          if (digit.hasMatch(token) && shape(token) != '0') shape(token),
        ],
    };
    for (final key in wording) {
      seen[key] = (seen[key] ?? 0) + 1;
    }
  }
  // Wording counts from its second record, so one saved mistake does not
  // repeat itself on the next photo.
  bool known(String key) => (seen[key] ?? 0) > 1;
  bool taught(String normalized) => normalized
      .split(gap)
      .any(
        (token) => known(token) || digit.hasMatch(token) && known(shape(token)),
      );
  final bareNumber = RegExp(r'^\d+$');
  bool notation(String text) =>
      parseParkingText(text, floors: floors, zones: zones).found;

  // Whatever can be saved and can be a place at all.
  final readable = RegExp('[A-Z0-9가-힣]');
  bool beside(OcrLine a, OcrLine b) {
    final unit = min(a.height, b.height);
    return max(a.left, b.left) - min(a.left + a.width, b.left + b.width) <=
            unit * 2 &&
        max(a.top, b.top) - min(a.top + a.height, b.top + b.height) <=
            unit * 1.5;
  }

  // The two halves of a plate, wherever its syllable was read.
  final plateHalves = <OcrLine>{};
  for (final upper in lines) {
    for (final lower in lines) {
      if (!identical(upper, lower) &&
          upper.top <= lower.top &&
          beside(upper, lower) &&
          _splitPlate.hasMatch(
            _normalizeParkingText(
              '${upper.text}${lower.text}',
            ).replaceAll(gap, ''),
          )) {
        plateHalves
          ..add(upper)
          ..add(lower);
      }
    }
  }
  final offered = <OcrLine>[];
  for (final line in lines) {
    final text = _normalizeParkingText(line.text);
    if (line.text.isEmpty ||
        // A line too long to save cannot be the sign.
        line.text.runes.length > maxLocationLabelLength ||
        !readable.hasMatch(text) ||
        noticeLine.hasMatch(text) ||
        _stamp.hasMatch(text) ||
        _phone.hasMatch(text) ||
        _plate.hasMatch(text) ||
        plateHalves.contains(line)) {
      continue;
    }
    offered.add(line);
  }
  if (offered.isEmpty) {
    return (picked: const [], ranked: const [], notices: const []);
  }

  // Each line is a sign, or a notice once its notice wording is taken away
  // and nothing written like a place is left.
  final familiar = <bool>[], notice = <bool>[];
  for (final line in offered) {
    final text = _normalizeParkingText(line.text);
    final rest = text.replaceAll(_noticeWording, ' ').trim();
    final worded = rest != text.trim();
    final bare =
        _bareNotices.contains(text.replaceAll(gap, '')) &&
        !zones.any((zone) => zone.toUpperCase() == text.trim());
    // 소화전 옆 C24 and 101동 입구 are places; 소화전 옆 is not.
    final left = rest.replaceAll(_beside, ' ');
    final place = notation(left) || _placeLeft.hasMatch(left);
    // A bare number this family saved does not vouch for a notice: 24 in
    // B2 24 says nothing about CCTV 24.
    final isTaught = worded
        ? text
              .split(gap)
              .any((token) => !bareNumber.hasMatch(token) && known(token))
        : taught(text);
    final isNotice = !isTaught && (bare || worded && !place);
    notice.add(isNotice);
    familiar.add(!isNotice && (isTaught || (worded ? place : notation(text))));
  }

  final tallest = offered.map((line) => line.height).reduce(max);
  double middle(OcrLine line) {
    final dx = line.left + line.width / 2 - 0.5;
    final dy = line.top + line.height / 2 - 0.5;
    return (1 - sqrt(dx * dx + dy * dy) / sqrt(0.5)).clamp(0.0, 1.0);
  }

  final scores = [
    for (final (index, line) in offered.indexed)
      (tallest > 0 ? line.height / tallest : 1.0) *
          (0.6 + 0.4 * middle(line)) *
          (familiar[index] ? 2 : 1),
  ];
  final order = List.generate(offered.length, (index) => index)
    ..sort((a, b) {
      // Every sign comes before any notice, however large the notice.
      if (notice[a] != notice[b]) return notice[a] ? 1 : -1;
      final byScore = scores[b].compareTo(scores[a]);
      return byScore != 0 ? byScore : a.compareTo(b);
    });
  final ranked = {for (final index in order) offered[index].text}.toList();
  final notices = {
    for (final index in order)
      if (notice[index]) offered[index].text,
  }.toList();
  if (notice[order.first]) {
    return (picked: const [], ranked: ranked, notices: notices);
  }

  // A sign often spans two lines, such as B2 above C24: keep lines of a
  // similar size that sit beside the best one.
  final best = offered[order.first];
  final picked = [order.first];
  var length = best.text.runes.length;
  for (var grew = true; grew && picked.length < 3;) {
    grew = false;
    for (final index in order) {
      final line = offered[index];
      if (notice[index] ||
          picked.any((chosen) => offered[chosen].text == line.text) ||
          line.height < best.height * 0.5 ||
          line.height * 0.5 > best.height ||
          length + 1 + line.text.runes.length > maxLocationLabelLength ||
          !picked.any((chosen) => beside(offered[chosen], line))) {
        continue;
      }
      picked.add(index);
      length += 1 + line.text.runes.length;
      grew = true;
      break;
    }
  }
  picked.sort((a, b) {
    final first = offered[a], second = offered[b];
    final sameRow =
        min(first.top + first.height, second.top + second.height) -
            max(first.top, second.top) >
        min(first.height, second.height) / 2;
    final byPlace = sameRow
        ? first.left.compareTo(second.left)
        : first.top.compareTo(second.top);
    return byPlace != 0 ? byPlace : a.compareTo(b);
  });
  return (
    picked: {for (final index in picked) offered[index].text}.toList(),
    ranked: ranked,
    notices: notices,
  );
}

/// What is wrong with a typed number plate, in words for the field, or null.
/// The same rule the server applies after it drops spaces and hyphens, so a
/// slip is caught while typing instead of after a round trip.
String? plateProblem(String typed) {
  final plate = _normalizeParkingText(typed).replaceAll(RegExp(r'[\s-]+'), '');
  if (plate.isEmpty) return '차량 번호를 입력해 주세요.';
  if (!RegExp(r'^[0-9A-Z가-힣]+$').hasMatch(plate)) {
    return '숫자와 글자만 입력해 주세요. 예: 123가 4567';
  }
  if (plate.runes.length < 2 || plate.runes.length > 20) {
    return '차량 번호는 2~20자로 입력해 주세요.';
  }
  return null;
}

/// A typed plate as it is printed on the car: 123가4567 reads 123가 4567.
/// Any other wording is kept, without stray spaces.
String tidyPlate(String typed) {
  final plate = typed.trim().replaceAll(RegExp(r'\s+'), ' ');
  final standard = RegExp(
    '^([0-9]{2,3}) ?([$_plateSyllables])[ -]?([0-9]{4})\$',
  ).firstMatch(_normalizeParkingText(plate));
  return standard == null
      ? plate
      : '${standard[1]}${standard[2]} ${standard[3]}';
}

/// Same rule as the native widgets: a value that already ends in its unit
/// keeps it, so '24번' never becomes '24번번'.
String zoneLabel(String zone, {String gap = ''}) =>
    zone.endsWith('구역') ? zone : '$zone$gap구역';
String spotLabel(String spot) => spot.endsWith('번') ? spot : '$spot번';

/// [now] is only passed by tests; the day words follow the device calendar.
String formatDate(DateTime date, {bool full = false, DateTime? now}) {
  final d = date.toLocal();
  final time =
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  if (full) return '${d.year}. ${d.month}. ${d.day}. $time';
  final today = (now ?? DateTime.now()).toLocal();
  // Calendar days, not 24-hour spans: 23:59 yesterday is '어제' at 00:01.
  final days = DateTime.utc(
    today.year,
    today.month,
    today.day,
  ).difference(DateTime.utc(d.year, d.month, d.day)).inDays;
  if (days == 0) return '오늘 $time';
  if (days == 1) return '어제 $time';
  return '${d.year == today.year ? '' : '${d.year}년 '}${d.month}월 ${d.day}일 $time';
}
