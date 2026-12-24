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
      // The phone number is not offered at all.
      expect(sign.ranked, hasLength(4));
      expect(sign.ranked.last, '출구 EXIT');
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
      final lines = [at('관리동', 0.3, 0.06), at('동문 3열', 0.7, 0.05)];
      expect(readSign(lines).picked, ['관리동']);
      expect(readSign(lines, history: ['동문 7열']).picked, ['관리동']);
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
    // What stands around a pillar in a real garage. Every case failed, or
    // offered the wrong line first, before notices and plates were told apart.
    group('garage clutter is not the location', () {
      OcrLine l(String text, double left, double top, double w, double h) =>
          OcrLine(text, left: left, top: top, width: w, height: h);
      final cases = <String, (List<OcrLine>, List<String>, List<String>)>{
        'a number plate larger than the sign': (
          [l('A-12', .4, .3, .2, .05), l('123가 4567', .3, .7, .4, .08)],
          ['A-12'],
          ['A-12'],
        ),
        'a number plate right under the sign': (
          [
            l('B2', .35, .3, .2, .1),
            l('C24', .33, .42, .25, .09),
            l('12가 3456', .3, .56, .3, .07),
          ],
          ['B2', 'C24'],
          ['B2', 'C24'],
        ),
        'a plate filling the frame with a small sign in the corner': (
          [l('123가4567', .3, .4, .4, .1), l('B2', .1, .1, .1, .04)],
          ['B2'],
          ['B2'],
        ),
        'a two-line commercial plate': (
          [
            l('서울 12 바', .35, .5, .3, .06),
            l('3456', .33, .57, .34, .09),
            l('D-07', .4, .2, .2, .05),
          ],
          ['D-07'],
          ['D-07'],
        ),
        'an electric charging banner': (
          [l('전기차 충전구역', .1, .15, .8, .1), l('B3 12', .4, .5, .2, .06)],
          ['B3 12'],
          ['B3 12', '전기차 충전구역'],
        ),
        'a disabled parking banner': (
          [l('장애인 전용 주차구역', .1, .15, .8, .1), l('C-07', .4, .5, .2, .06)],
          ['C-07'],
          ['C-07', '장애인 전용 주차구역'],
        ),
        'the big P of a parking symbol': (
          [
            l('P', .4, .2, .2, .2),
            l('B2', .3, .5, .15, .08),
            l('C24', .5, .5, .2, .08),
          ],
          ['B2', 'C24'],
          ['C24', 'B2', 'P'],
        ),
        'a speed limit': (
          [l('제한속도 10km/h', .2, .2, .6, .08), l('D-15', .4, .5, .2, .05)],
          ['D-15'],
          ['D-15', '제한속도 10km/h'],
        ),
        'a slow sign with a distance': (
          [l('주차장 내 서행 5km', .2, .2, .6, .08), l('D-15', .4, .5, .2, .05)],
          ['D-15'],
          ['D-15', '주차장 내 서행 5km'],
        ),
        'a women-priority banner': (
          [l('여성우선주차장', .1, .2, .8, .09), l('가-12', .4, .55, .2, .05)],
          ['가-12'],
          ['가-12', '여성우선주차장'],
        ),
        'a compact-car bay and an exit': (
          [
            l('경차전용', .2, .25, .6, .12),
            l('출구', .1, .05, .2, .08),
            l('A 27', .4, .55, .2, .06),
          ],
          ['A 27'],
          ['A 27', '경차전용', '출구'],
        ),
        'a large green exit sign': (
          [
            l('출구', .3, .3, .3, .15),
            l('EXIT', .32, .47, .26, .08),
            l('B1 A3', .1, .8, .2, .05),
          ],
          ['B1 A3'],
          ['B1 A3', '출구', 'EXIT'],
        ),
        'an elevator hall': (
          [
            l('엘리베이터', .2, .2, .5, .08),
            l('ELEVATOR', .25, .3, .4, .04),
            l('B2-17', .4, .6, .2, .05),
          ],
          ['B2-17'],
          ['B2-17', '엘리베이터', 'ELEVATOR'],
        ),
        'a camera notice': (
          [l('CCTV 24시간 녹화중', .1, .1, .8, .07), l('3A', .45, .5, .1, .05)],
          ['3A'],
          ['3A', 'CCTV 24시간 녹화중'],
        ),
        'a fire lane': (
          [
            l('소방차 전용구역', .1, .2, .8, .1),
            l('주차금지', .2, .35, .6, .1),
            l('B1 D08', .4, .7, .2, .05),
          ],
          ['B1 D08'],
          ['B1 D08', '주차금지', '소방차 전용구역'],
        ),
        'residents-only wording above the building and bay': (
          [
            l('입주민 전용', .2, .2, .6, .1),
            l('방문차량 주차금지', .15, .32, .7, .06),
            l('102동 B-31', .3, .6, .4, .05),
          ],
          ['102동 B-31'],
          ['102동 B-31', '입주민 전용', '방문차량 주차금지'],
        ),
        'arrows read as punctuation': (
          [
            l('→', .1, .4, .1, .1),
            l('B2', .35, .38, .2, .12),
            l('>>', .7, .4, .1, .1),
            l('C24', .33, .52, .25, .1),
          ],
          ['B2', 'C24'],
          ['B2', 'C24'],
        ),
        'the time stamped on the photo': (
          [l('2026.12.24 18:40', .6, .93, .35, .03), l('B4', .4, .4, .2, .1)],
          ['B4'],
          ['B4'],
        ),
        'a zone letter and its number read apart': (
          [l('C', .3, .4, .08, .1), l('24', .45, .4, .15, .1)],
          ['C', '24'],
          ['C', '24'],
        ),
        'a mart floor beside its pillar code': (
          [l('B2', .2, .4, .2, .15), l('F13', .5, .4, .3, .15)],
          ['B2', 'F13'],
          ['F13', 'B2'],
        ),
      };
      cases.forEach((name, expected) {
        test(name, () {
          final sign = readSign(expected.$1);
          expect(sign.picked, expected.$2);
          expect(sign.ranked, expected.$3);
        });
      });
      test('a unit or a zone number is not half a number plate', () {
        for (final place in ['103호', '12가', '24나', '지하 12다']) {
          expect(readSign([l(place, .3, .4, .4, .1)]).picked, [place]);
        }
        expect(
          readSign([
            l('103호', .3, .3, .3, .1),
            l('B2', .3, .45, .2, .1),
          ]).picked,
          ['103호', 'B2'],
        );
        // The syllable can sit on either line of a two-line plate.
        final split = readSign([
          l('서울 52', .35, .5, .3, .06),
          l('가 1234', .33, .57, .34, .09),
          l('D-07', .4, .2, .2, .05),
        ]);
        expect(split.ranked, ['D-07']);
      });
      test('a place beside a hydrant or a stair is still a place', () {
        for (final place in ['소화전 옆 C24', '계단 옆 A3', '101동 입구']) {
          final sign = readSign([
            l(place, .2, .3, .6, .08),
            l('관리동', .3, .7, .3, .06),
          ]);
          expect(sign.picked, [place]);
          expect(sign.notices, isEmpty);
        }
        expect(readSign([l('소화전 옆', .2, .3, .6, .08)]).picked, isEmpty);
        // 문의 is not read across the words of 후문 의자.
        expect(readSign([l('후문 의자 옆', .2, .3, .6, .08)]).picked, ['후문 의자 옆']);
      });
      test('phone numbers without hyphens are not offered', () {
        for (final phone in ['1588 1234', '010 1234 5678', '01012345678']) {
          final sign = readSign([
            l(phone, .2, .3, .6, .1),
            l('C 25', .4, .6, .2, .05),
          ]);
          expect(sign.ranked, ['C 25']);
        }
        // A building and a unit, or a long bay number, are not a phone.
        expect(readSign([l('123동 4567', .3, .4, .4, .1)]).picked, [
          '123동 4567',
        ]);
        expect(readSign([l('1234', .3, .4, .4, .1)]).picked, ['1234']);
      });
      test('a saved bay number does not vouch for a notice', () {
        final lines = [
          l('CCTV 24 시간', .1, .2, .8, .1),
          l('C 25', .4, .6, .2, .05),
        ];
        expect(readSign(lines, history: ['B2 24', 'B1 24']).picked, ['C 25']);
      });
      test('nothing is chosen when the photo holds only notices', () {
        final sign = readSign([
          l('출구', .3, .3, .3, .15),
          l('주차금지', .2, .5, .6, .1),
        ]);
        expect(sign.picked, isEmpty);
        expect(sign.ranked, ['출구', '주차금지']);
      });
      test('a notice word this family writes is a place again', () {
        final lines = [l('3번 출구', .3, .3, .4, .1), l('주차금지', .2, .6, .6, .1)];
        expect(readSign(lines).picked, ['3번 출구']);
        final gate = [l('동문 입구', .3, .3, .4, .1), l('관리동', .3, .6, .3, .08)];
        expect(readSign(gate).picked, ['관리동']);
        expect(readSign(gate, history: ['동문 입구', '동문 입구']).picked, ['동문 입구']);
      });
      test('P is a zone where the garage has one', () {
        final lines = [l('P', .4, .3, .2, .2), l('12', .42, .55, .16, .12)];
        expect(readSign(lines).picked, ['12']);
        expect(readSign(lines, zones: ['P', 'Q']).picked, ['P', '12']);
      });
      test('a place with a notice word inside keeps its whole wording', () {
        final sign = readSign([
          l('B2 출구 방향', .2, .3, .6, .08),
          l('소화전', .1, .8, .2, .06),
        ]);
        expect(sign.picked, ['B2 출구 방향']);
      });
    });
    test('native geometry and stray whitespace are normalised', () {
      final line = OcrLine.fromMap({'text': ' 103동\n P-27 ', 'height': 1});
      expect(line.text, '103동 P-27');
      expect(line.height, 1.0);
      expect(line.width, 0.0);
    });
  });
  group('Number plate entry', () {
    test('a plate is tidied the way it is printed on the car', () {
      expect(tidyPlate('123가4567'), '123가 4567');
      expect(tidyPlate('123가-4567'), '123가 4567');
      expect(tidyPlate(' 12 가 3456 '), '12가 3456');
      expect(tidyPlate('１２３가４５６７'), '123가 4567');
      // Anything else is kept as typed, without stray spaces.
      expect(tidyPlate('서울 12 가 3456'), '서울 12 가 3456');
      expect(tidyPlate('  외교  001-001 '), '외교 001-001');
      expect(tidyPlate('ABC 123'), 'ABC 123');
    });
    test('a slip is named before the server is asked', () {
      expect(plateProblem(''), '차량 번호를 입력해 주세요.');
      expect(plateProblem('  -  '), '차량 번호를 입력해 주세요.');
      expect(plateProblem('123가 4567'), isNull);
      expect(plateProblem('서울 12 가 3456'), isNull);
      expect(plateProblem('abc-123'), isNull);
      // A syllable still being composed, or punctuation.
      expect(plateProblem('123ㄱ 4567'), contains('숫자와 글자만'));
      expect(plateProblem('123가.4567'), contains('숫자와 글자만'));
      expect(plateProblem('7'), contains('2~20자'));
      expect(plateProblem('1' * 21), contains('2~20자'));
      expect(plateProblem('1' * 20), isNull);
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
