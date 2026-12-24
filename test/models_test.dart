import 'dart:math' show cos, pi, sin;

import 'package:carcar/core/models.dart';
import 'package:flutter_test/flutter_test.dart';

/// The boxes a phone held [degrees] off level reports: each line turned about
/// the centre of a portrait (3:4) photo, then boxed along the photo's axes.
List<OcrLine> tilted(List<OcrLine> lines, double degrees) {
  final turn = degrees * pi / 180, c = cos(turn), s = sin(turn);
  return [
    for (final line in lines)
      () {
        final dx = (line.left + line.width / 2 - 0.5) * 3;
        final dy = (line.top + line.height / 2 - 0.5) * 4;
        final across = line.width * 3, down = line.height * 4;
        final width = (across * c.abs() + down * s.abs()) / 3;
        final height = (across * s.abs() + down * c.abs()) / 4;
        return OcrLine(
          line.text,
          left: 0.5 + (dx * c - dy * s) / 3 - width / 2,
          top: 0.5 + (dx * s + dy * c) / 4 - height / 2,
          width: width,
          height: height,
        );
      }(),
  ];
}

/// One photo of a garage. A line is `text@left,top,width,height` in percent of
/// the photo; [picked] joins the lines expected in the field with ' + '.
class Scene {
  const Scene(
    this.lines,
    this.picked, {
    this.has = const [],
    this.lacks = const [],
    this.notices = const [],
  });
  final List<String> lines, has, lacks, notices;
  final String picked;

  List<OcrLine> get read => [for (final line in lines) _read(line.split('@'))];
  static OcrLine _read(List<String> parts) {
    final box = [for (final n in parts.last.split(',')) double.parse(n) / 100];
    return OcrLine(
      parts.sublist(0, parts.length - 1).join('@'),
      left: box[0],
      top: box[1],
      width: box[2],
      height: box[3],
    );
  }
}

const tiltScenes = <String, Scene>{
  // Apartment complexes.
  'a building number': Scene(['103동@35,38,30,12'], '103동'),
  'a unit line': Scene(['1204호@35,38,30,12'], '1204호'),
  'a building and line range': Scene([
    '101동 3~4호 라인@35,38,30,12',
  ], '101동 3~4호 라인'),
  'a unit range on an entrance pillar': Scene([
    '101~104호@35,38,30,12',
  ], '101~104호'),
  'a long unit range is not a phone number': Scene([
    '1501~1504호@35,38,30,12',
  ], '1501~1504호'),
  'a hyphenated unit range is not a phone number': Scene([
    '1501-1504호 라인@35,38,30,12',
  ], '1501-1504호 라인'),
  'a spaced pair of units is not a phone number': Scene([
    '1601 1602호@35,38,30,12',
  ], '1601 1602호'),
  'a building above its basement floor': Scene([
    '105동@35,38,30,12',
    'B2@35,52,30,10',
  ], '105동 + B2'),
  'floor 지하 1층': Scene(['지하 1층@35,38,30,12'], '지하 1층'),
  'floor 지하2층': Scene(['지하2층@35,38,30,12'], '지하2층'),
  'floor 지하 3층': Scene(['지하 3층@35,38,30,12'], '지하 3층'),
  'floor 지하4층': Scene(['지하4층@35,38,30,12'], '지하4층'),
  'floor 지하 5층': Scene(['지하 5층@35,38,30,12'], '지하 5층'),
  'floor 지하6층': Scene(['지하6층@35,38,30,12'], '지하6층'),
  'floor B1F': Scene(['B1F@35,38,30,12'], 'B1F'),
  'floor B6': Scene(['B6@35,38,30,12'], 'B6'),
  'floor B2F': Scene(['B2F@35,38,30,12'], 'B2F'),
  'floor, zone and bay on one line': Scene([
    '지하2층 B구역 37@35,38,30,12',
  ], '지하2층 B구역 37'),
  'floor above zone and bay': Scene([
    '지하 2층@35,38,30,12',
    'B구역 37@35,52,30,10',
  ], '지하 2층 + B구역 37'),
  'building, floor and pillar': Scene([
    '102동@35,25,30,9',
    'B3@35,37,30,12',
    'F-15@35,52,30,9',
  ], '102동 + B3 + F-15'),
  'a lobby beside the pillar': Scene(['103동 입구@35,38,30,12'], '103동 입구'),
  'an elevator hall of a building': Scene([
    '103동 엘리베이터@35,38,30,12',
  ], '103동 엘리베이터'),
  'a row of bays': Scene(['3라인@35,38,30,12'], '3라인'),
  'residents wording over the bay': Scene(
    ['입주민 전용@10,12,80,10', 'B-31@35,38,30,12'],
    'B-31',
    has: ['입주민 전용'],
  ),
  'only resident wording': Scene(
    ['입주민 전용@20,20,60,9', '방문차량 주차금지@20,34,60,9'],
    '',
    has: ['입주민 전용', '방문차량 주차금지'],
    notices: ['입주민 전용', '방문차량 주차금지'],
  ),
  'a visitor bay label alone': Scene(
    ['방문객@20,20,60,9'],
    '',
    has: ['방문객'],
    notices: ['방문객'],
  ),
  // Marts and department stores.
  'mart sign 딸기 3': Scene(['딸기 3@35,38,30,12'], '딸기 3'),
  'mart sign 기린 B12': Scene(['기린 B12@35,38,30,12'], '기린 B12'),
  'mart sign 파랑 A-14': Scene(['파랑 A-14@35,38,30,12'], '파랑 A-14'),
  'mart sign 3F 옥상': Scene(['3F 옥상@35,38,30,12'], '3F 옥상'),
  'mart sign 노랑 C07': Scene(['노랑 C07@35,38,30,12'], '노랑 C07'),
  'mart sign 코끼리 12': Scene(['코끼리 12@35,38,30,12'], '코끼리 12'),
  'mart sign 사과 B-05': Scene(['사과 B-05@35,38,30,12'], '사과 B-05'),
  'mart sign 옥상 A12': Scene(['옥상 A12@35,38,30,12'], '옥상 A12'),
  'mart sign B2 토끼': Scene(['B2 토끼@35,38,30,12'], 'B2 토끼'),
  'mart sign 보라 21': Scene(['보라 21@35,38,30,12'], '보라 21'),
  'mart sign 5F': Scene(['5F@35,38,30,12'], '5F'),
  'mart sign 주차타워 4층': Scene(['주차타워 4층@35,38,30,12'], '주차타워 4층'),
  'colour zone above its number': Scene([
    '파랑@35,38,30,12',
    'A-14@35,52,30,10',
  ], '파랑 + A-14'),
  'animal zone beside a floor': Scene([
    'B3@15,40,20,12',
    '기린@45,40,35,12',
  ], 'B3 + 기린'),
  'a sale banner over the zone': Scene(
    ['50% SALE@10,12,80,10', '딸기 3@35,38,30,12'],
    '딸기 3',
    has: ['50% SALE'],
  ),
  'only a sale banner': Scene(
    ['전 품목 30% 할인@20,20,60,9'],
    '',
    has: ['전 품목 30% 할인'],
    notices: ['전 품목 30% 할인'],
  ),
  'a cart return notice': Scene([
    '카트 보관소@10,75,40,5',
    'B12@35,38,30,12',
  ], 'B12'),
  // Airports, hospitals, towers.
  'airport short term row': Scene([
    'P1 동편 C구역 14열@35,38,30,12',
  ], 'P1 동편 C구역 14열'),
  'airport sign split over three lines': Scene([
    'P1 동편@35,25,30,8',
    'C구역@35,35,30,10',
    '14열@35,47,30,10',
  ], 'P1 동편 + C구역 + 14열'),
  'airport long term lot': Scene(['장기주차장 B-12@35,38,30,12'], '장기주차장 B-12'),
  'airport tower': Scene(['P2 서편 3층@35,38,30,12'], 'P2 서편 3층'),
  'airport fee board': Scene([
    'B-12@35,38,30,12',
    '1일 최대 9,000원@10,70,70,8',
    '30분당 600원@10,80,70,8',
  ], 'B-12'),
  'only an airport fee board': Scene(
    ['기본 30분 1,000원@20,20,60,9', '추가 10분당 500원@20,34,60,9'],
    '',
    has: ['기본 30분 1,000원', '추가 10분당 500원'],
    notices: ['기본 30분 1,000원', '추가 10분당 500원'],
  ),
  'hospital basement': Scene(['B2 암센터@35,38,30,12'], 'B2 암센터'),
  'hospital wards banner': Scene([
    '본관 주차장@10,12,80,10',
    'B1 E-22@35,38,30,12',
  ], 'B1 E-22'),
  'hospital patient discount notice': Scene(
    ['외래환자 주차정산@10,10,80,6', 'C-18@35,38,30,12'],
    'C-18',
    has: ['외래환자 주차정산'],
  ),
  'tower parking 3호기 12번': Scene(['3호기 12번@35,38,30,12'], '3호기 12번'),
  'tower parking 타워 2 15': Scene(['타워 2 15@35,38,30,12'], '타워 2 15'),
  'tower parking 2호기 7번': Scene(['2호기 7번@35,38,30,12'], '2호기 7번'),
  'tower parking 기계식 1-23': Scene(['기계식 1-23@35,38,30,12'], '기계식 1-23'),
  'tower parking 15번 팔레트': Scene(['15번 팔레트@35,38,30,12'], '15번 팔레트'),
  'office tower basement': Scene(['B4 오피스 K-03@35,38,30,12'], 'B4 오피스 K-03'),
  // Outdoor lots and row codes.
  'code A-12': Scene(['A-12@35,38,30,12'], 'A-12'),
  'code 가 구역 27': Scene(['가 구역 27@35,38,30,12'], '가 구역 27'),
  'code 나-05': Scene(['나-05@35,38,30,12'], '나-05'),
  'code 라 12': Scene(['라 12@35,38,30,12'], '라 12'),
  'code B02-A-03': Scene(['B02-A-03@35,38,30,12'], 'B02-A-03'),
  'code J23': Scene(['J23@35,38,30,12'], 'J23'),
  'code 3A 27': Scene(['3A 27@35,38,30,12'], '3A 27'),
  'code C-124': Scene(['C-124@35,38,30,12'], 'C-124'),
  'code A27': Scene(['A27@35,38,30,12'], 'A27'),
  'code B1 D08': Scene(['B1 D08@35,38,30,12'], 'B1 D08'),
  'code F-101': Scene(['F-101@35,38,30,12'], 'F-101'),
  'code AA-12': Scene(['AA-12@35,38,30,12'], 'AA-12'),
  'code 제2주차장 B': Scene(['제2주차장 B@35,38,30,12'], '제2주차장 B'),
  'code 12번': Scene(['12번@35,38,30,12'], '12번'),
  'code 007': Scene(['007@35,38,30,12'], '007'),
  'code T1-15': Scene(['T1-15@35,38,30,12'], 'T1-15'),
  'code P3': Scene(['P3@35,38,30,12'], 'P3'),
  'code B2-B03': Scene(['B2-B03@35,38,30,12'], 'B2-B03'),
  'code 103-12': Scene(['103-12@35,38,30,12'], '103-12'),
  // Signs split across lines, arrows and ranges.
  'floor over pillar': Scene(['B2@35,38,30,12', 'C24@35,52,30,10'], 'B2 + C24'),
  'zone over number': Scene(['C@35,38,30,12', '24@35,52,30,10'], 'C + 24'),
  'pillar beside floor': Scene([
    'B2@20,40,20,15',
    'F13@50,40,30,15',
  ], 'B2 + F13'),
  'korean zone over number': Scene([
    '가 구역@35,38,30,12',
    '27번@35,52,30,10',
  ], '가 구역 + 27번'),
  'a direction arrow before a bay range': Scene(
    ['← A1-A20@10,15,45,7', 'B2 A07@35,38,30,12'],
    'B2 A07',
    has: ['← A1-A20'],
  ),
  'only a direction to a bay range': Scene(
    ['← A1-A20@20,20,60,9'],
    '',
    has: ['← A1-A20'],
  ),
  'only a floor range': Scene(['B1~B3@20,20,60,9'], '', has: ['B1~B3']),
  'only floor ranges either way': Scene(
    ['지하1~3층@20,20,60,9', 'B1 ~ B6 →@20,34,60,9'],
    '',
    has: ['지하1~3층', 'B1 ~ B6 →'],
  ),
  'only a bay range with a tilde': Scene(
    ['C1~C40@20,20,60,9'],
    '',
    has: ['C1~C40'],
  ),
  'a floor range on the lift wall': Scene(
    ['B1~B3@10,12,80,10', 'B2@35,38,30,12'],
    'B2',
    has: ['B1~B3'],
  ),
  'a full width tilde range': Scene([
    'Ｂ１～Ｂ３@10,12,80,10',
    'C24@35,38,30,12',
  ], 'C24'),
  'an arrow beside the bay it marks': Scene(['C24 →@35,38,30,12'], 'C24 →'),
  'arrows read as glyphs': Scene(
    ['→@10,40,10,10', 'B2@35,38,30,12', '>>@70,40,10,10', 'C24@35,52,30,10'],
    'B2 + C24',
    lacks: ['→', '>>'],
  ),
  'mixed Korean and English': Scene([
    'B2 A구역 ZONE A@35,38,30,12',
  ], 'B2 A구역 ZONE A'),
  'Korean and English floor lines': Scene([
    '지하 1층@35,38,30,12',
    'B1 PARKING@35,52,30,10',
  ], '지하 1층 + B1 PARKING'),
  // Number plates of parked cars.
  'old two digit plate': Scene(
    ['A-12@40,30,20,5', '12가 3456@28,72,44,8'],
    'A-12',
    lacks: ['12가 3456'],
  ),
  'old plate without spaces': Scene(
    ['A-12@40,30,20,5', '52누3108@28,72,44,8'],
    'A-12',
    lacks: ['52누3108'],
  ),
  'new three digit plate': Scene(
    ['A-12@40,30,20,5', '123가 4567@28,72,44,8'],
    'A-12',
    lacks: ['123가 4567'],
  ),
  'regional plate': Scene(
    ['A-12@40,30,20,5', '서울 12 가 3456@28,72,44,8'],
    'A-12',
    lacks: ['서울 12 가 3456'],
  ),
  'regional plate without spaces': Scene(
    ['A-12@40,30,20,5', '경기37바1234@28,72,44,8'],
    'A-12',
    lacks: ['경기37바1234'],
  ),
  'rental or courier plate 하': Scene(
    ['A-12@40,30,20,5', '123하 4567@28,72,44,8'],
    'A-12',
    lacks: ['123하 4567'],
  ),
  'rental or courier plate 허': Scene(
    ['A-12@40,30,20,5', '123허 4567@28,72,44,8'],
    'A-12',
    lacks: ['123허 4567'],
  ),
  'rental or courier plate 배': Scene(
    ['A-12@40,30,20,5', '123배 4567@28,72,44,8'],
    'A-12',
    lacks: ['123배 4567'],
  ),
  'diplomatic plate': Scene(
    ['A-12@40,30,20,5', '외교 123-001@28,72,44,8'],
    'A-12',
    lacks: ['외교 123-001'],
  ),
  'consular plate': Scene(
    ['A-12@40,30,20,5', '영사 001 001@28,72,44,8'],
    'A-12',
    lacks: ['영사 001 001'],
  ),
  'temporary plate': Scene(
    ['A-12@40,30,20,5', '임시 1234@28,72,44,8'],
    'A-12',
    lacks: ['임시 1234'],
  ),
  'temporary running plate': Scene(
    ['A-12@40,30,20,5', '임시운행 서울 12345@28,72,44,8'],
    'A-12',
    lacks: ['임시운행 서울 12345'],
  ),
  'plate with a middle dot': Scene(
    ['A-12@40,30,20,5', '123가·4567@28,72,44,8'],
    'A-12',
    lacks: ['123가·4567'],
  ),
  'plate with a dot': Scene(
    ['A-12@40,30,20,5', '12가.3456@28,72,44,8'],
    'A-12',
    lacks: ['12가.3456'],
  ),
  'plate with hyphens': Scene(
    ['A-12@40,30,20,5', '123-가-4567@28,72,44,8'],
    'A-12',
    lacks: ['123-가-4567'],
  ),
  'plate with letter O for zero': Scene(
    ['A-12@40,30,20,5', '123가 45O7@28,72,44,8'],
    'A-12',
    lacks: ['123가 45O7'],
  ),
  'plate with letter I for one': Scene(
    ['A-12@40,30,20,5', 'I23가 4567@28,72,44,8'],
    'A-12',
    lacks: ['I23가 4567'],
  ),
  'plate with B for eight': Scene(
    ['A-12@40,30,20,5', '12가 34B6@28,72,44,8'],
    'A-12',
    lacks: ['12가 34B6'],
  ),
  'full width plate': Scene(
    ['A-12@40,30,20,5', '１２３가４５６７@28,72,44,8'],
    'A-12',
    lacks: ['１２３가４５６７'],
  ),
  'two line commercial plate': Scene(
    ['서울 12 바@35,50,30,6', '3456@33,57,34,9', 'D-07@40,20,20,5'],
    'D-07',
    lacks: ['서울 12 바', '3456'],
  ),
  'two line new plate': Scene(
    ['123가@35,70,30,6', '4567@33,77,34,9', 'D-07@40,20,20,5'],
    'D-07',
    lacks: ['123가', '4567'],
  ),
  'only a plate': Scene(['123가 4567@28,72,44,8'], '', lacks: ['123가 4567']),
  // Phone numbers, limits, charging, priority bays, fire, CCTV.
  'phone 02-123-4567': Scene(
    ['C 25@35,38,30,12', '02-123-4567@10,85,35,3'],
    'C 25',
    lacks: ['02-123-4567'],
  ),
  'phone 010-1234-5678': Scene(
    ['C 25@35,38,30,12', '010-1234-5678@10,85,35,3'],
    'C 25',
    lacks: ['010-1234-5678'],
  ),
  'phone 1588-1234': Scene(
    ['C 25@35,38,30,12', '1588-1234@10,85,35,3'],
    'C 25',
    lacks: ['1588-1234'],
  ),
  'phone 01012345678': Scene(
    ['C 25@35,38,30,12', '01012345678@10,85,35,3'],
    'C 25',
    lacks: ['01012345678'],
  ),
  'phone 031 123 4567': Scene(
    ['C 25@35,38,30,12', '031 123 4567@10,85,35,3'],
    'C 25',
    lacks: ['031 123 4567'],
  ),
  'phone O10-1234-5678': Scene(
    ['C 25@35,38,30,12', 'O10-1234-5678@10,85,35,3'],
    'C 25',
    lacks: ['O10-1234-5678'],
  ),
  'phone 010-1234-567O': Scene(
    ['C 25@35,38,30,12', '010-1234-567O@10,85,35,3'],
    'C 25',
    lacks: ['010-1234-567O'],
  ),
  'phone 견인 02-123-4567': Scene(
    ['C 25@35,38,30,12', '견인 02-123-4567@10,85,35,3'],
    'C 25',
    lacks: ['견인 02-123-4567'],
  ),
  'phone TEL.1670-0000': Scene(
    ['C 25@35,38,30,12', 'TEL.1670-0000@10,85,35,3'],
    'C 25',
    lacks: ['TEL.1670-0000'],
  ),
  'never a place: 2.3m': Scene(
    ['C 25@35,38,30,12', '2.3m@10,85,35,3'],
    'C 25',
    lacks: ['2.3m'],
  ),
  'never a place: 제한높이 2.3M': Scene(
    ['C 25@35,38,30,12', '제한높이 2.3M@10,85,35,3'],
    'C 25',
    lacks: ['제한높이 2.3M'],
  ),
  'never a place: H 2.1m': Scene(
    ['C 25@35,38,30,12', 'H 2.1m@10,85,35,3'],
    'C 25',
    lacks: ['H 2.1m'],
  ),
  'never a place: 2026.12.24': Scene(
    ['C 25@35,38,30,12', '2026.12.24@10,85,35,3'],
    'C 25',
    lacks: ['2026.12.24'],
  ),
  'never a place: 2026-12-24 18:40': Scene(
    ['C 25@35,38,30,12', '2026-12-24 18:40@10,85,35,3'],
    'C 25',
    lacks: ['2026-12-24 18:40'],
  ),
  'never a place: 18:40': Scene(
    ['C 25@35,38,30,12', '18:40@10,85,35,3'],
    'C 25',
    lacks: ['18:40'],
  ),
  'never a place: 09:00~22:00': Scene(
    ['C 25@35,38,30,12', '09:00~22:00@10,85,35,3'],
    'C 25',
    lacks: ['09:00~22:00'],
  ),
  'never a place: 2026년 12월 24일': Scene(
    ['C 25@35,38,30,12', '2026년 12월 24일@10,85,35,3'],
    'C 25',
    lacks: ['2026년 12월 24일'],
  ),
  'never a place: 12월 24일 오후 6시': Scene(
    ['C 25@35,38,30,12', '12월 24일 오후 6시@10,85,35,3'],
    'C 25',
    lacks: ['12월 24일 오후 6시'],
  ),
  'never a place: www.parking.co.kr': Scene(
    ['C 25@35,38,30,12', 'www.parking.co.kr@10,85,35,3'],
    'C 25',
    lacks: ['www.parking.co.kr'],
  ),
  'never a place: help@park.kr': Scene(
    ['C 25@35,38,30,12', 'help@park.kr@10,85,35,3'],
    'C 25',
    lacks: ['help@park.kr'],
  ),
  'notice beside a bay: 제한높이 2,3m': Scene(
    ['제한높이 2,3m@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['제한높이 2,3m'],
    notices: ['제한높이 2,3m'],
  ),
  'notice beside a bay: 높이 2300mm': Scene(
    ['높이 2300mm@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['높이 2300mm'],
    notices: ['높이 2300mm'],
  ),
  'notice beside a bay: 제한속도 10km/h': Scene(
    ['제한속도 10km/h@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['제한속도 10km/h'],
    notices: ['제한속도 10km/h'],
  ),
  'notice beside a bay: 서행 1Okm': Scene(
    ['서행 1Okm@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['서행 1Okm'],
    notices: ['서행 1Okm'],
  ),
  'notice beside a bay: SPEED LIMIT 10': Scene(
    ['SPEED LIMIT 10@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['SPEED LIMIT 10'],
    notices: ['SPEED LIMIT 10'],
  ),
  'notice beside a bay: NO PARKING': Scene(
    ['NO PARKING@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['NO PARKING'],
    notices: ['NO PARKING'],
  ),
  'notice beside a bay: NO SMOKING': Scene(
    ['NO SMOKING@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['NO SMOKING'],
    notices: ['NO SMOKING'],
  ),
  'notice beside a bay: EV CHARGING': Scene(
    ['EV CHARGING@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['EV CHARGING'],
    notices: ['EV CHARGING'],
  ),
  'notice beside a bay: 전기차 충전구역': Scene(
    ['전기차 충전구역@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['전기차 충전구역'],
    notices: ['전기차 충전구역'],
  ),
  'notice beside a bay: 급속충전 7kW': Scene(
    ['급속충전 7kW@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['급속충전 7kW'],
    notices: ['급속충전 7kW'],
  ),
  'notice beside a bay: 장애인 전용': Scene(
    ['장애인 전용@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['장애인 전용'],
    notices: ['장애인 전용'],
  ),
  'notice beside a bay: DISABLED': Scene(
    ['DISABLED@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['DISABLED'],
    notices: ['DISABLED'],
  ),
  'notice beside a bay: 경차전용': Scene(
    ['경차전용@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['경차전용'],
    notices: ['경차전용'],
  ),
  'notice beside a bay: 경형자동차': Scene(
    ['경형자동차@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['경형자동차'],
    notices: ['경형자동차'],
  ),
  'notice beside a bay: 여성우선': Scene(
    ['여성우선@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['여성우선'],
    notices: ['여성우선'],
  ),
  'notice beside a bay: 임산부 전용': Scene(
    ['임산부 전용@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['임산부 전용'],
    notices: ['임산부 전용'],
  ),
  'notice beside a bay: 어르신 우선': Scene(
    ['어르신 우선@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['어르신 우선'],
    notices: ['어르신 우선'],
  ),
  'notice beside a bay: 소화전': Scene(
    ['소화전@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['소화전'],
    notices: ['소화전'],
  ),
  'notice beside a bay: 옥내소화전': Scene(
    ['옥내소화전@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['옥내소화전'],
    notices: ['옥내소화전'],
  ),
  'notice beside a bay: 자동심장충격기': Scene(
    ['자동심장충격기@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['자동심장충격기'],
    notices: ['자동심장충격기'],
  ),
  'notice beside a bay: AED': Scene(
    ['AED@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['AED'],
    notices: ['AED'],
  ),
  'notice beside a bay: 완강기': Scene(
    ['완강기@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['완강기'],
    notices: ['완강기'],
  ),
  'notice beside a bay: 비상대피로': Scene(
    ['비상대피로@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['비상대피로'],
    notices: ['비상대피로'],
  ),
  'notice beside a bay: CCTV 작동중': Scene(
    ['CCTV 작동중@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['CCTV 작동중'],
    notices: ['CCTV 작동중'],
  ),
  'notice beside a bay: 방범용 CCTV': Scene(
    ['방범용 CCTV@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['방범용 CCTV'],
    notices: ['방범용 CCTV'],
  ),
  'notice beside a bay: 30분 1,000원': Scene(
    ['30분 1,000원@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['30분 1,000원'],
    notices: ['30분 1,000원'],
  ),
  'notice beside a bay: 1시간 3,000원': Scene(
    ['1시간 3,000원@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['1시간 3,000원'],
    notices: ['1시간 3,000원'],
  ),
  'notice beside a bay: 월정기권 80,000원': Scene(
    ['월정기권 80,000원@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['월정기권 80,000원'],
    notices: ['월정기권 80,000원'],
  ),
  'notice beside a bay: 영업시간 10시~22시': Scene(
    ['영업시간 10시~22시@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['영업시간 10시~22시'],
    notices: ['영업시간 10시~22시'],
  ),
  'notice beside a bay: 24시간 영업': Scene(
    ['24시간 영업@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['24시간 영업'],
    notices: ['24시간 영업'],
  ),
  'notice beside a bay: 세차 문의': Scene(
    ['세차 문의@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['세차 문의'],
    notices: ['세차 문의'],
  ),
  'notice beside a bay: 만차': Scene(
    ['만차@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['만차'],
    notices: ['만차'],
  ),
  'notice beside a bay: 나가는 곳': Scene(
    ['나가는 곳@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['나가는 곳'],
    notices: ['나가는 곳'],
  ),
  'notice beside a bay: 일방통행': Scene(
    ['일방통행@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['일방통행'],
    notices: ['일방통행'],
  ),
  'notice beside a bay: 지하주차장': Scene(
    ['지하주차장@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['지하주차장'],
    notices: ['지하주차장'],
  ),
  'notice beside a bay: IN': Scene(
    ['IN@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['IN'],
    notices: ['IN'],
  ),
  'notice beside a bay: UP': Scene(
    ['UP@10,8,80,9', 'D-07@40,60,20,5'],
    'D-07',
    has: ['UP'],
    notices: ['UP'],
  ),
  'nothing but a charger': Scene(
    ['전기차 충전구역@20,20,60,9', '급속충전@20,34,60,9'],
    '',
    has: ['전기차 충전구역', '급속충전'],
    notices: ['전기차 충전구역', '급속충전'],
  ),
  'nothing but a tariff': Scene(
    ['주차요금@20,20,60,9', '30분 1,000원@20,34,60,9'],
    '',
    has: ['주차요금', '30분 1,000원'],
    notices: ['주차요금', '30분 1,000원'],
  ),
  'nothing but opening hours': Scene(
    ['영업시간 10시~22시@20,20,60,9'],
    '',
    has: ['영업시간 10시~22시'],
  ),
  'nothing but a clearance': Scene(
    ['제한높이 2,3m@20,20,60,9'],
    '',
    has: ['제한높이 2,3m'],
    notices: ['제한높이 2,3m'],
  ),
  'nothing but a garage name': Scene(
    ['지하주차장@20,20,60,9'],
    '',
    has: ['지하주차장'],
    notices: ['지하주차장'],
  ),
  'a range of units with its building': Scene([
    '101동 101~104호@35,38,30,12',
  ], '101동 101~104호'),
  'a floor range beside a real floor in one line': Scene(
    ['B1~B3@10,12,80,10', '지하2층 B구역 37@35,38,30,12'],
    '지하2층 B구역 37',
    has: ['B1~B3'],
  ),
  'an arrowed pillar run': Scene(
    ['→ B1-B12@10,12,80,10', 'B7@35,38,30,12'],
    'B7',
    has: ['→ B1-B12'],
  ),
  'a bay called M': Scene(['3M@35,38,30,12'], '3M'),
  'a zone and bay ending in O': Scene(['BO1@35,38,30,12'], 'BO1'),
  // Review findings.
  'may be a unit: 103-1204': Scene(
    ['103-1204@35,38,30,12'],
    '',
    has: ['103-1204'],
  ),
  'may be a unit: 101-1201': Scene(
    ['101-1201@35,38,30,12'],
    '',
    has: ['101-1201'],
  ),
  'may be a unit: 1501-1504': Scene(
    ['1501-1504@35,38,30,12'],
    '',
    has: ['1501-1504'],
  ),
  'may be a unit: 103호 1204': Scene(
    ['103호 1204@35,38,30,12'],
    '',
    has: ['103호 1204'],
  ),
  'may be a unit: 123호 4567': Scene(
    ['123호 4567@35,38,30,12'],
    '',
    has: ['123호 4567'],
  ),
  'may be a unit: 123-4567': Scene(
    ['123-4567@35,38,30,12'],
    '',
    has: ['123-4567'],
  ),
  'a bay, not a plate: B12-가-1234': Scene([
    'B12-가-1234@35,38,30,12',
  ], 'B12-가-1234'),
  'a bay, not a plate: B10 가 1234': Scene([
    'B10 가 1234@35,38,30,12',
  ], 'B10 가 1234'),
  'a bay, not a plate: C24 가 1234': Scene([
    'C24 가 1234@35,38,30,12',
  ], 'C24 가 1234'),
  'a bay, not a plate: 103호 1204호': Scene([
    '103호 1204호@35,38,30,12',
  ], '103호 1204호'),
  'phone 1588-1234 호출': Scene(
    ['C 25@35,38,30,12', '1588-1234 호출@10,85,35,3'],
    'C 25',
    lacks: ['1588-1234 호출'],
  ),
  'phone 02-123-4567 호텔': Scene(
    ['C 25@35,38,30,12', '02-123-4567 호텔@10,85,35,3'],
    'C 25',
    lacks: ['02-123-4567 호텔'],
  ),
  'phone 견인 010-1234-5678 호이스트': Scene(
    ['C 25@35,38,30,12', '견인 010-1234-5678 호이스트@10,85,35,3'],
    'C 25',
    lacks: ['견인 010-1234-5678 호이스트'],
  ),
  'phone (02) 123-4567': Scene(
    ['C 25@35,38,30,12', '(02) 123-4567@10,85,35,3'],
    'C 25',
    lacks: ['(02) 123-4567'],
  ),
  'phone 02)123-4567': Scene(
    ['C 25@35,38,30,12', '02)123-4567@10,85,35,3'],
    'C 25',
    lacks: ['02)123-4567'],
  ),
  'phone 1800-1800': Scene(
    ['C 25@35,38,30,12', '1800-1800@10,85,35,3'],
    'C 25',
    lacks: ['1800-1800'],
  ),
  'a towing number does not beat a smaller code': Scene(
    ['견인 010-1234-5678 호이스트@10,12,80,14', 'B2 C24@40,55,20,8'],
    'B2 C24',
    lacks: ['견인 010-1234-5678 호이스트'],
  ),
  'temporary parking 임시 구역 1201': Scene([
    '임시 구역 1201@35,38,30,12',
  ], '임시 구역 1201'),
  'temporary parking 임시주차 1234': Scene(['임시주차 1234@35,38,30,12'], '임시주차 1234'),
  'temporary parking 임시 주차 1234': Scene([
    '임시 주차 1234@35,38,30,12',
  ], '임시 주차 1234'),
  'plate 임시 12345': Scene(
    ['A-12@40,30,20,5', '임시 12345@28,72,44,8'],
    'A-12',
    lacks: ['임시 12345'],
  ),
  'plate 임시 경기 1234': Scene(
    ['A-12@40,30,20,5', '임시 경기 1234@28,72,44,8'],
    'A-12',
    lacks: ['임시 경기 1234'],
  ),
  'plate 서울 바 1234': Scene(
    ['A-12@40,30,20,5', '서울 바 1234@28,72,44,8'],
    'A-12',
    lacks: ['서울 바 1234'],
  ),
  'plate 육 12 3456': Scene(
    ['A-12@40,30,20,5', '육 12 3456@28,72,44,8'],
    'A-12',
    lacks: ['육 12 3456'],
  ),
  'plate 합 12-3456': Scene(
    ['A-12@40,30,20,5', '합 12-3456@28,72,44,8'],
    'A-12',
    lacks: ['합 12-3456'],
  ),
  'a code beside a span: B1~B3 C24': Scene([
    'B1~B3 C24@35,38,30,12',
  ], 'B1~B3 C24'),
  'a code beside a span: B2 C1~C40': Scene([
    'B2 C1~C40@35,38,30,12',
  ], 'B2 C1~C40'),
  'a numbered or named place beats a tiny shop sign: 방문객 12': Scene([
    '방문객 12@35,38,30,12',
    '스타벅스@10,10,15,3',
  ], '방문객 12'),
  'a numbered or named place beats a tiny shop sign: 입주민 12': Scene([
    '입주민 12@35,38,30,12',
    '스타벅스@10,10,15,3',
  ], '입주민 12'),
  'a numbered or named place beats a tiny shop sign: 할인마트 3': Scene([
    '할인마트 3@35,38,30,12',
    '스타벅스@10,10,15,3',
  ], '할인마트 3'),
  'a numbered or named place beats a tiny shop sign: 영업동': Scene([
    '영업동@35,38,30,12',
    '스타벅스@10,10,15,3',
  ], '영업동'),
  'a numbered or named place beats a tiny shop sign: 어르신 3': Scene([
    '어르신 3@35,38,30,12',
    '스타벅스@10,10,15,3',
  ], '어르신 3'),
  'a smaller code beats 일 최대 15,000': Scene([
    '일 최대 15,000@20,15,60,14',
    'B2 C24@40,55,20,8',
  ], 'B2 C24'),
  'only 일 최대 15,000': Scene(
    ['일 최대 15,000@20,20,60,9'],
    '',
    has: ['일 최대 15,000'],
    notices: ['일 최대 15,000'],
  ),
  'a smaller code beats 토 할인 50': Scene([
    '토 할인 50@20,15,60,14',
    'B2 C24@40,55,20,8',
  ], 'B2 C24'),
  'only 토 할인 50': Scene(
    ['토 할인 50@20,20,60,9'],
    '',
    has: ['토 할인 50'],
    notices: ['토 할인 50'],
  ),
  'a smaller code beats H 2300': Scene([
    'H 2300@20,15,60,14',
    'B2 C24@40,55,20,8',
  ], 'B2 C24'),
  'only H 2300': Scene(
    ['H 2300@20,20,60,9'],
    '',
    has: ['H 2300'],
    notices: ['H 2300'],
  ),
  'a smaller code beats PM 10': Scene([
    'PM 10@20,15,60,14',
    'B2 C24@40,55,20,8',
  ], 'B2 C24'),
  'only PM 10': Scene(
    ['PM 10@20,20,60,9'],
    '',
    has: ['PM 10'],
    notices: ['PM 10'],
  ),
  'a smaller code beats 15,000': Scene([
    '15,000@20,15,60,14',
    'B2 C24@40,55,20,8',
  ], 'B2 C24'),
  'only 15,000': Scene(
    ['15,000@20,20,60,9'],
    '',
    has: ['15,000'],
    notices: ['15,000'],
  ),
  'a span is only a chip: ▶ A1-A20': Scene(
    ['▶ A1-A20@35,38,30,12'],
    '',
    has: ['▶ A1-A20'],
  ),
  'a smaller code beats ▶ A1-A20': Scene([
    '▶ A1-A20@20,15,60,14',
    'B2 C24@40,55,20,8',
  ], 'B2 C24'),
  'a span is only a chip: ⬅ A1-A20': Scene(
    ['⬅ A1-A20@35,38,30,12'],
    '',
    has: ['⬅ A1-A20'],
  ),
  'a smaller code beats ⬅ A1-A20': Scene([
    '⬅ A1-A20@20,15,60,14',
    'B2 C24@40,55,20,8',
  ], 'B2 C24'),
  'a span is only a chip: ➜ A1-A20': Scene(
    ['➜ A1-A20@35,38,30,12'],
    '',
    has: ['➜ A1-A20'],
  ),
  'a smaller code beats ➜ A1-A20': Scene([
    '➜ A1-A20@20,15,60,14',
    'B2 C24@40,55,20,8',
  ], 'B2 C24'),
  'a span is only a chip: 1-3층': Scene(['1-3층@35,38,30,12'], '', has: ['1-3층']),
  'a smaller code beats 1-3층': Scene([
    '1-3층@20,15,60,14',
    'B2 C24@40,55,20,8',
  ], 'B2 C24'),
  'a span is only a chip: C1 - C40': Scene(
    ['C1 - C40@35,38,30,12'],
    '',
    has: ['C1 - C40'],
  ),
  'a smaller code beats C1 - C40': Scene([
    'C1 - C40@20,15,60,14',
    'B2 C24@40,55,20,8',
  ], 'B2 C24'),
  'a span is only a chip: ← B1F-B3F': Scene(
    ['← B1F-B3F@35,38,30,12'],
    '',
    has: ['← B1F-B3F'],
  ),
  'a smaller code beats ← B1F-B3F': Scene([
    '← B1F-B3F@20,15,60,14',
    'B2 C24@40,55,20,8',
  ], 'B2 C24'),
  'a span is only a chip: ← 지하1-3층': Scene(
    ['← 지하1-3층@35,38,30,12'],
    '',
    has: ['← 지하1-3층'],
  ),
  'a smaller code beats ← 지하1-3층': Scene([
    '← 지하1-3층@20,15,60,14',
    'B2 C24@40,55,20,8',
  ], 'B2 C24'),
  'a span is only a chip: A1-A20': Scene(
    ['A1-A20@35,38,30,12'],
    '',
    has: ['A1-A20'],
  ),
  'a smaller code beats A1-A20': Scene([
    'A1-A20@20,15,60,14',
    'B2 C24@40,55,20,8',
  ], 'B2 C24'),
  'a span is only a chip: B1F-B3F': Scene(
    ['B1F-B3F@35,38,30,12'],
    '',
    has: ['B1F-B3F'],
  ),
  'a smaller code beats B1F-B3F': Scene([
    'B1F-B3F@20,15,60,14',
    'B2 C24@40,55,20,8',
  ], 'B2 C24'),
  'a bay with a short end is a code': Scene(['A1-20@35,38,30,12'], 'A1-20'),
  'a padded run is one code with an arrow': Scene([
    'B2-B03 →@35,38,30,12',
  ], 'B2-B03 →'),
  'an at sign is not an address: C24@B2': Scene([
    'C24@B2@35,38,30,12',
  ], 'C24@B2'),
  'an at sign is not an address: @B2': Scene(['@B2@35,38,30,12'], '@B2'),
  'a four digit bay after a floor and zone is not a plate': Scene([
    'B2 가 1234@35,38,30,12',
  ], 'B2 가 1234'),
  'a facility number is not an hour': Scene(['A12 시설@35,38,30,12'], 'A12 시설'),
  'a room beside a number is not a price': Scene([
    'B1 12 원무과@35,38,30,12',
  ], 'B1 12 원무과'),
  'an arrowed run of units is a direction': Scene(
    ['→ 101~104호@10,12,80,10', 'B7@35,38,30,12'],
    'B7',
    has: ['→ 101~104호'],
  ),
  'only a korean zone range': Scene(['가1~가20@20,20,60,9'], '', has: ['가1~가20']),
  'only a wave dash range': Scene(['B1〜B3@20,20,60,9'], '', has: ['B1〜B3']),
  'only a floor range with units': Scene(
    ['지하 1층~지하 3층@20,20,60,9'],
    '',
    has: ['지하 1층~지하 3층'],
  ),
  'only an arrow to a run of units': Scene(
    ['→ 101~104호@20,20,60,9'],
    '',
    has: ['→ 101~104호'],
  ),
  // Advertising and store names.
  'a shop sign smaller than the pillar code': Scene(
    ['스타벅스@10,10,40,5', 'B2 C24@35,38,30,12'],
    'B2 C24',
    has: ['스타벅스'],
  ),
  'a larger advert does not beat a parking code': Scene(
    ['행복부동산@10,12,70,13', 'C-24@40,55,20,8'],
    'C-24',
    has: ['행복부동산'],
  ),
  'a web address on an advert': Scene(
    ['B2@35,38,30,12', 'WWW.CARWASH.COM@10,70,70,7'],
    'B2',
    lacks: ['WWW.CARWASH.COM'],
  ),
  // OCR noise: offered as written, never corrected.
  'noisy B2 C2O': Scene(['B2 C2O@35,38,30,12'], 'B2 C2O'),
  'noisy B2 CZ4': Scene(['B2 CZ4@35,38,30,12'], 'B2 CZ4'),
  'noisy 8 2 C24': Scene(['8 2 C24@35,38,30,12'], '8 2 C24'),
  'noisy Bl': Scene(['Bl@35,38,30,12'], 'Bl'),
  'noisy B2 C-2A': Scene(['B2 C-2A@35,38,30,12'], 'B2 C-2A'),
  'noisy S2': Scene(['S2@35,38,30,12'], 'S2'),
  'noisy C--24': Scene(['C--24@35,38,30,12'], 'C--24'),
  'noisy C24-': Scene(['C24-@35,38,30,12'], 'C24-'),
  'noisy B 2': Scene(['B 2@35,38,30,12'], 'B 2'),
  'noisy C - 24': Scene(['C - 24@35,38,30,12'], 'C - 24'),
  'noisy B2C24': Scene(['B2C24@35,38,30,12'], 'B2C24'),
  'noisy b2 c24': Scene(['b2 c24@35,38,30,12'], 'b2 c24'),
  'noisy b2': Scene(['b2@35,38,30,12'], 'b2'),
  'noisy Ｂ２ Ｃ２４': Scene(['Ｂ２ Ｃ２４@35,38,30,12'], 'Ｂ２ Ｃ２４'),
  'noisy Ｃ－２４': Scene(['Ｃ－２４@35,38,30,12'], 'Ｃ－２４'),
  'noisy 지하 2중': Scene(['지하 2중@35,38,30,12'], '지하 2중'),
  'noisy 지하2충 B구역': Scene(['지하2충 B구역@35,38,30,12'], '지하2충 B구역'),
  'noisy B2.': Scene(['B2.@35,38,30,12'], 'B2.'),
  'noisy ·C24': Scene(['·C24@35,38,30,12'], '·C24'),
  'noisy C24,': Scene(['C24,@35,38,30,12'], 'C24,'),
  'noisy A구 역 12': Scene(['A구 역 12@35,38,30,12'], 'A구 역 12'),
  'noisy B-2 A-007': Scene(['B-2 A-007@35,38,30,12'], 'B-2 A-007'),
  'noisy 기린 Bl2': Scene(['기린 Bl2@35,38,30,12'], '기린 Bl2'),
  'noisy 파랑 A14': Scene(['파랑 A14@35,38,30,12'], '파랑 A14'),
  'noisy zone b 12': Scene(['zone b 12@35,38,30,12'], 'zone b 12'),
  'split floor and bay tokens': Scene([
    'B 2@35,38,30,12',
    'C - 24@35,52,30,10',
  ], 'B 2 + C - 24'),
  'a stray rule beside the code': Scene(
    ['|@28,38,3,12', 'C24@35,38,30,12', '—@68,44,8,2'],
    'C24',
    lacks: ['|', '—'],
  ),
  'a noisy code under a noisy banner': Scene([
    '주차 금지@10,12,80,10',
    'B2C24@35,38,30,12',
  ], 'B2C24'),
  // Long small print beside a short code.
  'a long direction line under the pillar code': Scene([
    'C24@38,40,24,9',
    '101동 102동 103동 방면@15,56,70,3.5',
  ], 'C24'),
  'a long direction line over the pillar code': Scene([
    '101동 102동 103동 방면@15,28,70,3.5',
    'C24@38,40,24,9',
  ], 'C24'),
  'long direction lines around a floor and pillar': Scene([
    '101동 102동 103동 방면@15,26,70,3.5',
    'B2@40,38,16,9',
    'C24@38,50,24,9',
    '관리사무소 옆 재활용 분리수거장 이용 안내@12,64,76,3',
  ], 'B2 + C24'),
  'a long resident notice beside a building code': Scene([
    '입주민 차량 이외의 주차를 금지합니다 관리사무소@6,30,88,3.5',
    '102동 B-31@30,48,40,7',
  ], '102동 B-31'),
  'a long advert under a mart sign': Scene([
    '딸기 3@35,38,30,10',
    '행복한 쇼핑 되세요 고객님 감사합니다@10,55,80,3.5',
  ], '딸기 3'),
  // Lines a real engine (RapidOCR, Korean) returned for garage images;
  // the last two guard the roundel rule.
  'a roundel beside the code': Scene(
    [
      'B4-F15@30.2,34.8,39.7,9.3',
      '10@78.5,38.3,15.1,8.6',
      '제한속도@77.2,50.5,16.6,4.1',
      '서울 52@68.0,85.2,15.9,4.4',
      '가 1234@64.8,89.0,22.2,5.7',
    ],
    'B4-F15',
    notices: ['10', '제한속도'],
  ),
  'a roundel left of the building': Scene(
    [
      '103동@29.4,33.0,41.3,13.4',
      '10@7.3,38.5,15.0,8.3',
      '제한속도@6.2,50.6,16.1,3.9',
    ],
    '103동',
    notices: ['10'],
  ),
  'a roundel larger than the sign': Scene(
    [
      '지하1층 12번 기둥@40.0,36.5,22.3,3.0',
      '10@76.7,38.3,12.2,7.0',
      '제한속도@76.3,48.3,13.4,3.3',
      '34나 5678@12.1,83.1,29.6,7.0',
    ],
    '지하1층 12번 기둥',
    notices: ['10'],
  ),
  'a roundel larger than an airport row': Scene(
    [
      'P1 동편 C구역 14열@31.4,37.0,36.9,3.9',
      '10@78.6,38.5,14.9,8.3',
      '제한속도@77.4,50.6,16.3,3.9',
    ],
    'P1 동편 C구역 14열',
    notices: ['10'],
  ),
  'a garbled camera notice': Scene([
    '지하 2층 B구역 37@31.3,36.8,36.9,4.4',
    'CTT크TT@74.0,42.4,23.2,3.8',
  ], '지하 2층 B구역 37'),
  'a garbled charging bay': Scene(
    [
      'B2-C24@30.6,34.9,39.4,8.6',
      '전기차@3.6,38.0,21.6,6.6',
      '충편구역@2.8,45.1,23.1,5.4',
    ],
    'B2-C24',
    notices: ['전기차'],
  ),
  'a loose jamo beside the sign': Scene([
    'B2-C24@30.6,34.9,39.4,8.6',
    'ㅅT@73.9,42.4,23.3,3.8',
  ], 'B2-C24'),
  'a missed sign leaves nothing filled': Scene(
    [
      'ET@71.9,2.8,12.7,3.8',
      '전기차@74.8,13.5,21.9,6.9',
      '층천구역@74.3,21.1,21.4,5.0',
      'ILE@58.2,87.8,34.6,4.4',
    ],
    '',
    notices: ['전기차'],
  ),
  'a bay under its floor and over a notice': Scene(
    ['B2@40,30,20,9', '27@42,41,16,9', '주차금지@35,52,30,5'],
    'B2 + 27',
    notices: ['주차금지'],
  ),
  'a bay number away from any notice': Scene(
    ['127@40,40,20,12', '제한속도@75,75,20,4'],
    '127',
    notices: ['제한속도'],
  ),
};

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
  group('Scenes read from garage photos', () {
    tiltScenes.forEach((name, scene) {
      test(name, () {
        final sign = readSign(scene.read);
        expect(sign.picked.join(' + '), scene.picked);
        for (final line in scene.has) {
          expect(sign.ranked, contains(line));
        }
        for (final line in scene.lacks) {
          expect(sign.ranked, isNot(contains(line)));
        }
        for (final line in scene.notices) {
          expect(sign.notices, contains(line));
        }
      });
    });
  });
  group('A tilted phone reads the same', () {
    // How far off level a scene still reads as it does upright, where that is
    // less than 20 degrees. These are short small print or a banner, whose
    // width says too little to undo the tilt.
    const holdsTo = {
      'hospital wards banner': 0,
      'a cart return notice': 10,
      'a shop sign smaller than the pillar code': 10,
    };
    for (final angle in [5, -5, 10, -10, 15, -15, 20, -20]) {
      test('at $angle degrees', () {
        tiltScenes.forEach((name, scene) {
          if (scene.lines.length < 2 || scene.picked.isEmpty) return;
          if (angle.abs() > (holdsTo[name] ?? 20)) return;
          final sign = readSign(tilted(scene.read, angle.toDouble()));
          expect(sign.picked.join(' + '), scene.picked, reason: name);
        });
      });
    }
    test('text running up the photo keeps its box', () {
      final sign = readSign(const [
        OcrLine('C24', left: .45, top: .3, width: .09, height: .3),
        OcrLine('관리동', left: .2, top: .8, width: .3, height: .08),
      ]);
      expect(sign.picked, ['C24']);
    });
    test('a short code in a landscape photo is not shrunk', () {
      // Glyphs a tenth of the photo high, in fractions of a 4:3 photo.
      for (final (code, width) in [('C24', .135), ('B2', .09), ('7', .045)]) {
        final sign = readSign([
          const OcrLine('관리동', left: .3, top: .2, width: .2, height: .095),
          OcrLine(code, left: .4, top: .55, width: width, height: .1),
        ]);
        expect(sign.ranked.first, code);
      }
    });
  });
  test('each notice word alone is a notice and fills nothing', () {
    const words = [
      '장애인전용주차구역', '무인정산기', '국가유공자', '들어오는곳', '엘리베이터', '주차장내',
      '나가는곳', '일방통행', '진입금지', '주차금지', '정차금지', '출입금지', '관계자외',
      '관리사무소', '제한높이', '높이제한', '통과높이', '제한속도', '경차전용', '여성우선', '여성전용',
      '가족배려', '친환경차', '급속충전', '충전구역', '전용구역', '주차구역', '방화셔터', '셔틀버스',
      '사전정산', '분리수거', '비상구', '비상벨', '승강기', '계단실', '화장실', '장애인', '임산부',
      '전기차', '충전소', '소화전', '소화기', '소방차', '방화문', '촬영중', '녹화중', '월주차',
      '하역장', '재활용', '관리실', '과태료', '미끄럼', '출구', '입구', '비상', '계단', '경차', '여성',
      '충전', '소방', '금지', '정지', '서행', '촬영', '녹화', '금연', '정산', '전용', '우선', '문의',
      '견인', '요금', '무료', '주의', '위험', '경고', '안전', '만차', '이내', '이하', '자동심장충격기',
      '방문차량', '정기권', '방문객', '입주민', '어르신', '노약자', '완강기', '대피로', '기본', '추가',
      '최대',
      '높이',
      '경형',
      '할인',
      '영업',
      'ENTRANCE',
      'ELEVATOR',
      'COMPACT',
      'WAY OUT',
      'EXIT', 'ELEV', 'SLOW', 'STOP', 'CCTV', 'TEL', 'OUT', 'EV', 'SPEED LIMIT',
      'NO PARKING', 'NO SMOKING', 'DISABLED', 'AED', //
    ];
    for (final word in words) {
      final sign = readSign([OcrLine(word, width: 0.5, height: 0.1)]);
      expect(sign.picked, isEmpty, reason: word);
      expect(sign.notices, [word], reason: word);
    }
  });
  test('saved wording lets a building and unit be filled in', () {
    for (final unit in ['103-1204', '103호 1204']) {
      final sign = readSign([OcrLine(unit)], history: [unit, unit]);
      expect(sign.picked, [unit]);
    }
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
    test('a span of floors or bays fills nothing', () {
      for (final span in ['B1~B3', '지하1~3층', 'C1~C40', '← A1-A20']) {
        expect(parseParkingText(span).found, isFalse, reason: span);
      }
      final result = parseParkingText('지하1~3층\nB2\nC24');
      expect(result.floor, 'B2');
      expect(result.spot, '24');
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
