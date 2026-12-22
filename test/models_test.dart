import 'package:carcar/core/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const vehicle = Vehicle(
    id: 'car',
    ownerId: 'owner',
    name: '차',
    plate: '12가 3456',
    apartment: '집',
  );
  test('defaults expose five floors per level and both zone alphabets', () {
    expect(vehicle.floors, [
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
    ]);
    expect(vehicle.zones, [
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
    ]);
    for (final zone in ['F', '가', '바']) {
      expect(ParkingDraft(floor: 'F1', zone: zone).validate(), isNull);
    }
    expect(const ParkingDraft(floor: 'B6', zone: 'A').validate(), isNull);
  });
  test('server configuration is preserved even when matching old defaults', () {
    final data = vehicle
        .copyWith(
          floors: ['B1', 'B2', 'B3', 'B4'],
          zones: ['A', 'B', 'C', 'D', 'E'],
        )
        .toJson();
    final restored = Vehicle.fromJson(data);
    expect(restored.floors, ['B1', 'B2', 'B3', 'B4']);
    expect(restored.zones, ['A', 'B', 'C', 'D', 'E']);
  });
  group('Sign lines chosen from a photo', () {
    OcrLine at(String text, double top, double height, {double left = 0.3}) =>
        OcrLine(text, left: left, top: top, width: 0.4, height: height);
    test('keeps the large central sign and leaves small print behind', () {
      final sign = readSign([
        at('출구 EXIT', 0.05, 0.03),
        at('B2', 0.36, 0.12),
        at('C24', 0.5, 0.1),
        at('주차장 내 서행 5km', 0.7, 0.03),
        at('관리사무소 02-123-4567', 0.9, 0.02),
      ]);
      expect(sign.picked, ['B2', 'C24']);
      expect(sign.ranked, hasLength(5));
      expect(sign.ranked.take(2), unorderedEquals(['B2', 'C24']));
    });
    // Measured from iOS Vision reading rendered garage photos.
    test('Vision output: pillar sign among exit, notice and phone lines', () {
      final sign = readSign(const [
        OcrLine('출구 EXIT >>', left: .072, top: .060, width: .221, height: .031),
        OcrLine('경차 전용', left: .696, top: .186, width: .136, height: .028),
        OcrLine('B2', left: .350, top: .354, width: .239, height: .117),
        OcrLine('C24', left: .324, top: .555, width: .295, height: .087),
        OcrLine(
          '주차장 내 서행 5km',
          left: .545,
          top: .798,
          width: .242,
          height: .025,
        ),
        OcrLine(
          '관리사무소 02-123-4567',
          left: .060,
          top: .933,
          width: .269,
          height: .020,
        ),
      ]);
      expect(sign.picked, ['B2', 'C24']);
    });
    test('Vision output: custom label under a larger no-parking banner', () {
      final sign = readSign(const [
        OcrLine('주차금지', left: .157, top: .096, width: .607, height: .114),
        OcrLine('103동', left: .359, top: .439, width: .246, height: .071),
        OcrLine('P-27', left: .377, top: .539, width: .200, height: .054),
        OcrLine('소화기', left: .062, top: .823, width: .124, height: .035),
        OcrLine('CCTV 촬영중', left: .545, top: .914, width: .202, height: .026),
      ]);
      expect(sign.picked, ['103동', 'P-27']);
    });
    test('joins an unfamiliar building name written beside the code', () {
      expect(readSign([at('103동', 0.4, 0.06), at('P-27', 0.48, 0.06)]).picked, [
        '103동',
        'P-27',
      ]);
    });
    test('a larger banner does not beat a label shaped like parking', () {
      final lines = [at('주차금지', 0.2, 0.12), at('C24', 0.5, 0.07)];
      expect(readSign(lines).picked.first, 'C24');
    });
    test('earlier locations teach an apartment its own wording', () {
      final lines = [at('소화기', 0.3, 0.06), at('동문 3열', 0.7, 0.05)];
      expect(readSign(lines).picked, ['소화기']);
      expect(readSign(lines, history: ['동문 7열']).picked, ['소화기']);
      expect(readSign(lines, history: ['동문 7열', '동문 2열']).picked, ['동문 3열']);
    });
    test('old records holding a whole photo of text teach nothing', () {
      final lines = [at('주차금지', 0.1, 0.114), at('P-27', 0.54, 0.054)];
      const old = '주차금지 103동 P-27 소화기 CCTV 촬영중';
      expect(readSign(lines, history: [old]).picked, ['P-27']);
      expect(readSign(lines, history: [old, old]).picked, ['P-27']);
      expect(readSign(lines, history: ['주차금지']).picked, ['P-27']);
    });
    test('a large bare bay number beats small notation-like print', () {
      expect(readSign([at('127', 0.4, 0.2), at('1층 출입문', 0.8, 0.05)]).picked, [
        '127',
      ]);
      final gate = [at('동문', 0.4, 0.1), at('TEL 02-123-4567', 0.7, 0.06)];
      expect(readSign(gate).picked, ['동문']);
      final call = [at('동문', 0.4, 0.1), at('TEL 1588-1234', 0.7, 0.06)];
      expect(readSign(call).picked, ['동문']);
      final limit = [at('동문', 0.4, 0.1), at('제한높이 H 2.3M', 0.7, 0.06)];
      expect(readSign(limit).picked, ['동문']);
    });
    test('picked lines follow their place in the photo, not arrival', () {
      expect(readSign([at('C24', 0.5, 0.1), at('B2', 0.36, 0.12)]).picked, [
        'B2',
        'C24',
      ]);
      final row = [
        at('C24', 0.4, 0.1, left: 0.55),
        OcrLine('B2', left: 0.2, top: 0.41, width: 0.2, height: 0.1),
      ];
      expect(readSign(row).picked, ['B2', 'C24']);
    });
    test('the same text read twice does not crowd out its neighbour', () {
      final sign = readSign([
        at('C24', 0.3, 0.06),
        at('C24', 0.37, 0.06),
        at('C24', 0.44, 0.06),
        at('B2', 0.51, 0.06),
      ]);
      expect(sign.picked, ['C24', 'B2']);
    });
    test('far apart signs are not merged', () {
      final sign = readSign([
        at('C24', 0.45, 0.1, left: 0.3),
        at('C25', 0.1, 0.09, left: 0),
      ]);
      expect(sign.picked, ['C24']);
      expect(sign.ranked, ['C24', 'C25']);
    });
    test('never picks more than the location field can hold', () {
      final long = '가' * (maxLocationLabelLength + 1);
      expect(readSign([at(long, 0.4, 0.2)]).picked, isEmpty);
      final picked = readSign([
        for (var row = 0; row < 6; row++)
          at('안내문 $row', 0.2 + row * 0.07, 0.06),
      ]).picked;
      expect(picked, hasLength(3));
      expect(readSign(const []).picked, isEmpty);
    });
    test('lines with no known place are all still offered', () {
      final sign = readSign(const [OcrLine('정문 옆'), OcrLine('B2')]);
      expect(sign.ranked.first, 'B2');
      expect(sign.picked, ['정문 옆', 'B2']);
    });
    test('native geometry and stray whitespace are normalised', () {
      final line = OcrLine.fromMap({'text': ' 103동\n P-27 ', 'height': 1});
      expect(line.text, '103동 P-27');
      expect(line.height, 1.0);
      expect(line.width, 0.0);
    });
  });
  group('Parking OCR suggestions', () {
    test('extracts floor, zone and spot from an English sign', () {
      final result = parseParkingText('B2\nC24');
      expect(result.floor, 'B2');
      expect(result.zone, 'C');
      expect(result.spot, '24');
      expect(result.rawText, 'B2\nC24');
    });
    test('recognizes Korean floor and zone labels', () {
      final result = parseParkingText('지하 3층\nD구역\n번호 18');
      expect(result.floor, 'B3');
      expect(result.zone, 'D');
      expect(result.spot, '18');
    });
    test('normalizes lower case and separated floor numbers', () {
      final result = parseParkingText('b-2\na-007');
      expect(result.floor, 'B2');
      expect(result.zone, 'A');
      expect(result.spot, '007');
    });
    test('normalizes fullwidth B and minus sign', () {
      expect(parseParkingText('Ｂ－2\nC24').floor, 'B2');
    });
    test('does not turn a floor number into a parking spot', () {
      final result = parseParkingText('B2');
      expect(result.floor, 'B2');
      expect(result.zone, isNull);
      expect(result.spot, isNull);
    });
    test('suggests floors outside apartment configuration', () {
      final result = parseParkingText('B8 C24');
      expect(result.floor, 'B8');
      expect(result.zone, 'C');
    });
    test('reads unfamiliar zones and normalizes common ground floor signs', () {
      for (final floor in ['지상 8층', '8F', '8층', 'Ｆ８']) {
        final result = parseParkingText('$floor / ＡＢ－００７');
        expect(result.floor, 'F8');
        expect(result.zone, 'AB');
        expect(result.spot, '007');
      }
      final result = parseParkingText('옥상 / 동문구역 / 12번', floors: ['옥상']);
      expect(result.floor, '옥상');
      expect(result.zone, '동문');
      expect(result.spot, '12');
    });
    test('reads a separate spot line and preserves a configured zone unit', () {
      final result = parseParkingText('B9\n동문구역\n008', zones: ['동문구역']);
      expect(result.zone, '동문구역');
      expect(result.spot, '008');
    });
    test('accepts detached short zones while ignoring direction signs', () {
      for (final zone in ['AA', '사']) {
        final result = parseParkingText('B8\n$zone\n007\nUP\n출구');
        expect(result.zone, zone);
        expect(result.spot, '007');
      }
      expect(parseParkingText('B8\nIN\n24').zone, isNull);
    });
    test('an explicit zone marker wins over a floor-shaped label', () {
      for (final label in ['ZONE B3', 'B3 구역', '구역 B3']) {
        final result = parseParkingText('B2\n$label\n24');
        expect(result.floor, 'B2');
        expect(result.zone, 'B3');
        expect(result.spot, '24');
      }
    });
    test('keeps a configured numbered zone intact on an unlisted rooftop', () {
      for (final zone in ['C24', 'AB-007']) {
        final result = parseParkingText('옥상\n$zone', zones: [zone]);
        expect(result.floor, '옥상');
        expect(result.zone, zone);
        expect(result.spot, isNull);
      }
    });
    test('uses custom apartment floors and zones', () {
      final result = parseParkingText('B8 Z42', floors: ['B8'], zones: ['Z']);
      expect(result.floor, 'B8');
      expect(result.zone, 'Z');
      expect(result.spot, '42');
    });
    test('keeps conflicting floors unresolved', () {
      expect(parseParkingText('B2 B3 C24').floor, isNull);
    });
    test('repeated same floor is not considered a conflict', () {
      expect(parseParkingText('B2 지하2층 C24').floor, 'B2');
    });
    test('does not choose arbitrarily between conflicting zones', () {
      final result = parseParkingText('B2 C24 D25');
      expect(result.floor, 'B2');
      expect(result.zone, isNull);
      expect(result.spot, isNull);
    });
    test('does not choose arbitrarily between conflicting spots', () {
      final result = parseParkingText('B2 C24 C25');
      expect(result.zone, 'C');
      expect(result.spot, isNull);
    });
    test('empty or unrelated text gives no suggestion', () {
      expect(parseParkingText('').found, isFalse);
      expect(parseParkingText('엘리베이터 입구 안내').found, isFalse);
    });
  });
  group('Parking input validation', () {
    test(
      'one-line locations validate independently and distinguish retries',
      () {
        const first = ParkingDraft(locationLabel: '서문');
        expect(first.validate(), isNull);
        expect(
          first.fingerprint,
          isNot(const ParkingDraft(locationLabel: '정문').fingerprint),
        );
        expect(ParkingDraft(locationLabel: '🚗' * 80).validate(), isNull);
        for (final invalid in [' ', '서문\n옆', '🚗' * 81]) {
          expect(ParkingDraft(locationLabel: invalid).validate(), isNotNull);
        }
        expect(
          const ParkingDraft(locationLabel: '서문', zone: 'A').validate(),
          isNotNull,
        );
      },
    );
    test('accepts optional empty spot and note', () {
      expect(const ParkingDraft(floor: 'B2', zone: 'C').validate(), isNull);
    });
    test('accepts custom labels and rejects invalid labels', () {
      expect(const ParkingDraft(floor: 'B8', zone: '서문').validate(), isNull);
      expect(ParkingDraft(floor: '🚗' * 20, zone: '동 2').validate(), isNull);
      for (final value in ['', ' ', ' 서문', 'A\nB', 'A\u007fB', '🚗' * 21]) {
        expect(ParkingDraft(floor: value, zone: 'A').validate(), isNotNull);
        expect(ParkingDraft(floor: 'B2', zone: value).validate(), isNotNull);
      }
    });
    test('accepts length boundary and rejects excess', () {
      expect(
        ParkingDraft(
          floor: 'B2',
          zone: 'C',
          spot: '1' * 20,
          note: '가' * 500,
        ).validate(),
        isNull,
      );
      expect(
        ParkingDraft(floor: 'B2', zone: 'C', spot: '1' * 21).validate(),
        isNotNull,
      );
      expect(
        ParkingDraft(floor: 'B2', zone: 'C', note: '가' * 501).validate(),
        isNotNull,
      );
    });
    test('counts Unicode codepoints consistently with PostgreSQL length', () {
      expect(
        ParkingDraft(floor: 'B2', zone: 'C', spot: '🚗' * 20).validate(),
        isNull,
      );
      expect(
        ParkingDraft(floor: 'B2', zone: 'C', spot: '🚗' * 21).validate(),
        isNotNull,
      );
    });
    test('formats location without adding an absent spot', () {
      final record = ParkingRecord(
        id: 'record',
        vehicleId: 'car',
        floor: 'B2',
        zone: 'C',
        spot: '',
        note: '',
        createdBy: 'owner',
        createdAt: DateTime(2026),
      );
      expect(record.position, 'B2 · C구역');
    });
    test('deleted account author remains a readable historical record', () {
      final record = ParkingRecord.fromJson({
        'id': 'retained-record',
        'vehicle_id': 'car',
        'floor': 'B2',
        'zone': 'C',
        'spot': '24',
        'note': '보관된 가족 기록',
        'created_by': null,
        'created_at': '2026-11-02T01:30:00Z',
      });
      expect(record.createdBy, isEmpty);
      expect(record.position, 'B2 · C구역 · 24번');
      expect(record.note, '보관된 가족 기록');
    });
    test(
      'a compatibility floor remains a label across server and demo JSON',
      () {
        final row = {
          'id': 'label-record',
          'vehicle_id': 'car',
          'floor': 'B2',
          'zone': '',
          'location_label': 'B2',
          'created_at': '2026-12-07T02:00:00Z',
        };
        final record = ParkingRecord.fromJson(row);
        expect(record.floor, isEmpty);
        expect(record.position, 'B2');
        final stored = record.toJson();
        expect(stored['floor'], 'B2');
        expect(ParkingRecord.fromJson(stored).floor, isEmpty);
      },
    );
    test('preserves timestamp instant through JSON round trip', () {
      final record = ParkingRecord(
        id: 'record',
        vehicleId: 'car',
        floor: 'B2',
        zone: 'C',
        spot: '24',
        note: '입구',
        createdBy: 'owner',
        createdAt: DateTime.utc(2026, 11, 2, 1, 30),
      );
      final copy = ParkingRecord.fromJson(record.toJson());
      expect(copy.createdAt.isAtSameMomentAs(record.createdAt), isTrue);
      expect(copy.position, 'B2 · C구역 · 24번');
    });
    test('a typed unit is not repeated, like the home screen widgets', () {
      expect(zoneLabel('A'), 'A구역');
      expect(zoneLabel('A', gap: ' '), 'A 구역');
      expect(zoneLabel('A구역'), 'A구역');
      expect(zoneLabel('A구역', gap: ' '), 'A구역');
      expect(spotLabel('24'), '24번');
      expect(spotLabel('24번'), '24번');
      final record = ParkingRecord(
        id: 'record',
        vehicleId: 'car',
        floor: 'B2',
        zone: 'A구역',
        spot: '24번',
        note: '',
        createdBy: 'owner',
        createdAt: DateTime(2026),
      );
      expect(record.position, 'B2 · A구역 · 24번');
    });
  });

  group('Record time', () {
    final now = DateTime(2026, 11, 11, 16, 50);
    String at(DateTime date, [DateTime? when]) =>
        formatDate(date, now: when ?? now);
    test('today and yesterday are named, older days are spelled out', () {
      expect(at(DateTime(2026, 11, 11, 16, 41)), '오늘 16:41');
      expect(at(DateTime(2026, 11, 10, 19, 34)), '어제 19:34');
      expect(at(DateTime(2026, 11, 9, 5, 20)), '11월 9일 05:20');
      expect(at(DateTime(2026, 1, 3, 9, 5)), '1월 3일 09:05');
    });
    test('the day changes at midnight, not after 24 hours', () {
      final parked = DateTime(2026, 11, 10, 23, 59);
      expect(at(parked, DateTime(2026, 11, 10, 23, 59, 59)), '오늘 23:59');
      expect(at(parked, DateTime(2026, 11, 11, 0, 0)), '어제 23:59');
      expect(at(parked, DateTime(2026, 11, 11, 23, 59)), '어제 23:59');
      expect(at(parked, DateTime(2026, 11, 12, 0, 0)), '11월 10일 23:59');
      // Midnight itself belongs to the new day.
      expect(
        at(DateTime(2026, 11, 11), DateTime(2026, 11, 11, 0, 1)),
        '오늘 00:00',
      );
    });
    test('another year shows the year, except across a new year night', () {
      expect(at(DateTime(2025, 11, 11, 16, 41)), '2025년 11월 11일 16:41');
      expect(
        at(DateTime(2025, 12, 31, 23, 50), DateTime(2026, 1, 1, 0, 10)),
        '어제 23:50',
      );
      expect(
        at(DateTime(2025, 12, 30, 23, 50), DateTime(2026, 1, 1, 0, 10)),
        '2025년 12월 30일 23:50',
      );
    });
    test('a record ahead of the device clock is never called today', () {
      expect(at(DateTime(2026, 11, 12, 0, 5)), '11월 12일 00:05');
    });
    test('the full form keeps the year and ignores the day words', () {
      expect(
        formatDate(DateTime(2026, 11, 11, 16, 41), full: true, now: now),
        '2026. 11. 11. 16:41',
      );
    });
  });
}
