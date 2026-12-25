# Design

## 현재 기준 · 2026-12-24

이 절이 디자인의 단일 기준이다. 아래의 모든 절(날짜가 붙은 절 포함)과 다르면 이 절을 따른다. 아래 내용은 결정의 이력으로 남긴다. 값은 `lib/app/theme.dart`의 `Palette`·`AppText`와 `lib/shared/components.dart`에 있고, 바꿀 때는 코드와 이 절을 함께 고친다. 색의 기본 구성(크림 캔버스, 네이비 표지판, 파란 주 버튼)과 화면 구조는 2026-12-23 절 그대로다.

### 글자

NotoSansKR Regular(400)와 Bold(700)만 쓴다. 화면 글자의 최소 크기는 13이다.

| 역할 (`AppText`) | 크기 / 굵기 / 줄 높이 | 쓰는 곳 | 글자 배율 상한 |
| --- | --- | --- | --- |
| `pageTitle` | 26 / 700 / 1.3 | 화면 제목 | 1.3 |
| `title` | 20 / 700 / 1.4 | 홈의 차 이름, 시트·빈 화면 제목, 대화상자 제목, 가족 카드의 차 이름 | 1.3 (대화상자 제목과 가족 카드의 차 이름은 앱에서 상한을 두지 않는다. 위젯 추가 안내의 제목은 1.3) |
| `action` | 16 / 700 / 기본 | 주 버튼. 입력값과 힌트는 같은 16에 400 | 없음 |
| `label` | 15 / 700 / 기본 | 보조·글자 버튼, 칩, 행 제목 | 없음 (층·구역 칩은 1.3) |
| `body` | 14 / 400 / 1.6 | 본문, 대화상자, 표지판의 메모·시각·작성자 | 없음 (표지판의 시각·작성자는 1.6) |
| `caption` | 13 / 400 / 1.5 | 부제, 안내 상자, 묶음 이름, 이력의 시각 | 없음 (홈 머리글의 번호·아파트, 표지판의 ‘마지막 주차 위치’, 체험 안내 상자, 로그인 화면의 소개는 1.3. 잠깐 뜨는 알림은 본문이고 1.6) |

자간은 `action`·`label`·`body`·`caption`이 0, `pageTitle`이 -0.9, `title`이 -0.5다. 낱말을 붙이는 `KeepAllText`는 역할과 관계없이 0이다.

역할 밖의 크기는 다음뿐이다.

- 위치 표지판: 한 줄 위치 60/52/44/40/34/28, 층 64(설명 없는 층 40), 구역 32, 번호 26, 기록 없음 24. 배율 상한 1.3(기록 없음 문구는 상한 없음).
- 주차 위치 입력값 20/700, 로그인 화면 제목 36(좁으면 28)과 그 아래 한 줄 16, 넓은 화면의 화면 제목 30, 브랜드 글자 21·28.
- 하단 탭과 넓은 화면의 옆 메뉴는 배율 상한이 1.3이다. 옆 메뉴 이름은 `label`이다.
- 하단 탭 이름 11. 320px·1.3배에서 네 이름이 한 줄에 들어가야 해서 13을 지키지 못하는 유일한 예외이며 항상 아이콘과 함께 쓴다.
- 원 안의 이름 첫 글자(홈)와 안내 번호는 13/700으로 고정하고 글자 배율을 따르지 않는다.

### 간격

새로 넣는 간격은 4 / 8 / 12 / 16 / 24만 쓴다. 화면 좌우 여백은 20(`screenGutter`, 넓은 화면 44), 시트 좌우 여백은 모든 시트가 16(`sheetGutter`)이다. 시트 안의 글자 링크는 좌우 안쪽 여백이 4다. 카드 안쪽 18~22와 예전부터 있던 6·10·14·18·20·22 간격은 아직 남아 있다. 새로 쓰지 않고, 그 자리를 고칠 때 가까운 단계로 옮긴다.

### 모서리와 높이

| 종류 | 모서리 | 높이 |
| --- | --- | --- |
| 카드와 위치 표지판 | 24 | 내용만큼 |
| 시트(위쪽만), 대화상자, 하단 탭, 넓은 화면의 옆 메뉴 | 28 | 탭 72 |
| 주 버튼 (`FilledButton`) | 18 | 56 |
| 보조 버튼 (`OutlinedButton`) | 18 | 52. 로그인 화면의 Google 버튼만 옆의 Apple 버튼에 맞춰 56 |
| 글자 버튼 | 18 | 48 |
| 버튼 옆 카메라·앨범 버튼 | 18 | 옆 버튼과 같게 56·52 |
| 입력칸, 안내 상자 | 16 | 내용만큼 |
| 칩 | 14 | 층·구역 칩은 칠해진 면까지 48 |
| 한 줄에 안 들어가는 위치 선택 | 14 | 전체 폭의 행, 최소 48, 글자만큼 늘어남 |
| 촬영한 사진 미리보기 | 12 | 64 |
| 아래에서 뜨는 알림(스낵바) | 18 | 내용만큼 |

입력칸의 이름은 값이 있든 없든 칸 안 위쪽에 작게 둔다. 비어 있을 때 보일 예시가 있으면 힌트로 적는다.

### 상태 색

| 상태 | 토큰 | 대비 |
| --- | --- | --- |
| 누를 수 없는 버튼 | 면 `disabled` #D5D9E1, 글자 `disabledInk` #6E7888 | 3.15:1. 누를 수 없는 상태라 4.5:1 대상이 아니다. 보조 버튼의 크림색 `soft`와 구별되는 차가운 회색이다 |
| 바꿀 수 없는 스위치 행 | 제목과 아이콘 `muted` #56627A | 흰 카드에서 6.1:1 |
| 바꿀 수 없는 스위치 | 꺼짐: 손잡이 `switchOutline`, 테두리 `disabled`, 바탕 `soft`. 켜짐: 흰 손잡이, 바탕 `switchOutline` | 손잡이가 흰 카드에서 3.1:1 |
| 사진을 읽는 중인 촬영 버튼 | 면 `highlight` #DCE6FB, 글자 `accentDeep` #173D9B | 7.7:1 |
| 삭제·제거·나가기 확인 | 면 `roseInk` #95452D, 흰 글자 (`confirmAction(destructive: true)`) | 6.6:1 |
| 오류 안내 | 면 `rose` #FFEDE7, 글자 `roseInk` | 5.9:1 |
| 눌림 | 면 위에 글자색을 10% 얹는 Material 기본값. 따로 색을 두지 않는다 | |
| 꺼진 스위치 | 손잡이 `muted`, 테두리 `switchOutline` #8A92A3, 바탕 `soft` | 흰 카드에서 손잡이 6.1:1, 테두리 3.1:1 |
| 켜진 스위치 | 흰 손잡이, 바탕 `accent` #2457CE | 6.3:1 |

‘누를 수 없는 버튼’의 회색을 쓰지 않는 예외는 둘이다. 새로고침 버튼은 불러오는 동안 흰 면을 유지하고 안에 진행 표시를 보인다. 시트 닫기 버튼은 저장하는 동안 면이 `soft`에서 `canvas`로 옅어진다.

되돌릴 수 없거나 접근을 잃는 확인에만 `destructive`를 쓴다. 입력을 그만두는 확인은 해당하지 않는다. 그 확인에서는 남는 쪽(‘계속 입력’)이 주 버튼이고 ‘나가기’는 글자 버튼이다(`confirmAction(prefersCancel: true)`). 스위치는 iPhone에서도 앱의 Material 스위치를 쓴다.

### 문구

- 문장은 낱말 사이에서만 줄을 바꾼다. 본문·부제·안내에는 `KeepAllText`를 쓴다. 낱말 안에 U+2060을 넣어 그리고, 화면 낭독에는 원래 문장을 준다. 이 위젯은 자간을 0으로 둔다(넣은 문자마다 자간이 더해지기 때문이다). 한 줄보다 긴 낱말은 그 안에서 나뉜다. 위치 표지판의 큰 글자는 자간이 필요해 아직 적용하지 않았다.
- 저장된 위치 값은 홈, 이력, 위치 선택 어디에서도 자르지 않는다. 한 줄에 들어가는 위치는 칩으로, 넘치는 위치는 전체 폭의 행으로 보인다. 홈 머리글의 차 이름과 번호는 한 줄, 아파트는 두 줄까지이며 넘치면 줄인다.
- 따로 줄을 바꿀 수 있는 두 값(차 번호와 아파트, 표지판의 시각과 작성자)은 가운뎃점 없이 8px 띄운다. 한 문장으로 이어 쓰는 부제와 이력 행(엄마 · 어제 22:20, 층 10개 · 구역 12개)은 ‘ · ’로 나눈다.
- 말투는 해요체다. 개인정보 처리 안내는 법적 고지라서 합니다체를 쓰는 예외다.
- 지난 기록의 목록은 탭 이름과 같이 ‘이력’이라고 부른다(주차 이력). 한 건과 저장하는 동작은 ‘기록’이다(주차 기록하기, 검색한 기록이 없어요).
- 이력 검색은 띄어쓰기, 가운뎃점, 붙임표, 대소문자를 가리지 않는다. 행에 보이는 위치·메모·작성자와 함께 같은 곳을 부르는 다른 말로도 찾는다: B2와 지하 2층, F3과 지상 3층, C구역 24번과 C24. 한 줄로 적은 위치는 적은 글자로만 찾는다. 숫자는 잇거나 자르지 않는다: 24로 ‘B2 4번’이나 124를 찾지 않는다. 구분 기호만 적으면 결과가 없다.
- 체험에서 할 수 없는 일은 실제로 하는 방법을 알려 준다(가족 초대 안내, 계정 삭제). ‘체험 종료’는 기록이 이 기기에 남는다고 말하고, 남은 기록이 있으면 로그인 화면의 버튼은 ‘이어서 체험하기’다.
- 시각은 `오늘 HH:mm` / `어제 HH:mm` / `M월 d일 HH:mm`, 다른 해는 앞에 `yyyy년`을 붙인다. 초대 기한은 `M월 d일 HH:mm까지`다. `2026. 12. 24.` 형식은 쓰지 않는다.

### 접근성 최소 기준

- 누르는 곳은 48×48 이상. 구역 칩은 여섯 칸이 기본이고, 쓸 수 있는 폭이 308px보다 좁으면(320px 화면) 세 칸으로 바꿔 48px 폭을 지킨다.
- 글자 대비 4.5:1 이상. 누를 수 없는 버튼만 예외다. `test/chip_contrast_test.dart`가 색 조합을 확인한다.
- 글자 2배에서도 홈의 ‘주차 기록하기’, 기록 시트의 저장과 닫기, 하단 탭 네 개는 잘리거나 가려지지 않고, 필요하면 스크롤해서 누를 수 있어야 한다. 기준 화면은 320×568이다. 저장 버튼은 글자 배율 1.3까지 시트 아래에 고정되고, 그보다 크면 내용 끝으로 내려간다. 휴대폰의 홈에서는 배율이 1.3보다 크면 ‘주차 기록하기’를 하단 탭 위에 고정한다. 그래서 스크롤하지 않아도 보인다. 글자 2배·320×568에서도 마지막 주차 위치는 처음 화면에 보인다. 이때 체험 안내 상자는 표지판 아래로 내려간다. 저장에 성공하면 홈을 맨 위로 올려 새 위치를 보인다. 시트의 저장 버튼이 내려가므로 ‘알림 쉬는 시간’의 ‘시간 저장’은 320×760·2배에서 처음 화면 아래에 있고 스크롤해야 보인다.
- 상태를 색만으로 알리지 않는다. 오류에는 아이콘, 삭제 확인에는 동작 이름을 함께 쓴다. 칩의 선택은 `ink`와 `soft`의 밝기 차이(11.7:1)로 구별되므로 색만으로 알리는 것으로 보지 않으며, 화면 낭독에도 선택 상태를 준다.

### 사진에서 위치 읽기

원칙: 위치일 수 있는 줄은 말없이 버리지 않는다. 확실하지 않으면 채우지 않고 선택지로 보인다. 규칙은 `lib/core/models.dart`의 `readSign`에 있다.

- 아예 보여 주지 않는 것: 차량 번호판(지역명이 붙은 것, 임시·외교·군용, 두 줄로 읽힌 것 포함), 전화번호, 날짜와 시각, 인터넷·메일 주소, `2.3m` 같은 소수 치수, 저장할 수 있는 길이를 넘는 줄, 글자나 숫자가 없는 줄.
- 선택지로만 보이고 저절로 채우지 않는 것:
  - 주차장 안내문(출구, 경차전용, 전기차 충전구역, `P`). 표지판을 찾았으면 선택지에서도 뺀다. 안내 낱말이 있어도 자리를 말하는 줄(소화전 옆 C24, 101동 입구)은 표지판으로 본다.
  - 범위와 방향 안내(`B1~B3`, `← A1-A20`).
  - 위치인지 아닌지 갈리는 줄(`103-1204`, `103호 1204`).
  - 안내문 바로 위아래에 붙은 숫자(제한속도 표지의 `10`). 같은 숫자가 표지판과도 붙어 있으면 표지판 쪽으로 본다.
  - 구역 글자 없이 `…구역`으로 끝나는 이름(`충편구역`처럼 잘못 읽힌 안내문이 많다)과 대문자 두세 글자 조각(`ET`). 차량 설정의 구역이거나 저장한 표현이면 위치로 본다.
- 표지판에 이웃 줄을 붙일 때, 낱자모가 섞이거나 한글과 영문이 뒤섞인 줄(`ㅅT`, `CTT크TT`)은 붙이지 않는다.
- 기울어진 사진: 줄의 높이는 글자 수와 폭으로 가늠한 높이를 넘지 않게 본다. 긴 작은 글씨가 기울어져 커 보이는 일을 막는다. 세로 사진(3:4)을 가정한다.
- 뒤의 두 가지는 이 가족이 같은 표현을 두 번 이상 저장했으면 저절로 채울 수 있다. 안내문도 저장한 낱말이 있으면 위치로 본다. 숫자만 같은 것은 근거로 삼지 않는다.
- 선택지는 여섯 개까지다. 가능성이 높은 줄이 먼저 온다.

확인한 범위: 손으로 적은 장면 299개(기울기 ±5°~±20° 포함)와, 합성한 표지판 사진 240장을 실제 OCR 엔진(RapidOCR, 한국어)으로 읽은 결과다. 뒤의 것에서 잘못 채운 경우는 1장이다. 휴대폰의 Apple Vision·ML Kit이 아니고 실제 주차장 사진도 아니므로, 실사용 정확도를 말하지는 않는다.

### 문제가 생겼을 때

원칙: 무슨 일이 있었는지, 무엇이 남아 있는지, 다음에 무엇을 하면 되는지를 말한다. 이 기기에 저장해 둔 값을 최신이라고 하지 않는다. 서버가 확인하기 전에는 저장했다고도, 저장하지 못했다고도 단정하지 않는다.

- 앱을 켜고 아직 확인하지 못한 위치: ‘저장된 위치예요. 최신 위치를 확인하고 있어요.’ 확인에 실패하면 ‘최신 위치를 확인하지 못했어요. 오늘 18:40에 확인한 위치예요.’ 시각을 모르면 ‘이전에 확인한 위치예요.’ 연결이 아닌 원인을 알면 뒤에 붙인다.
- 원인을 알면 연결 탓으로 돌리지 않는다: 로그인 만료, 서버 문제, Apple 로그인 실패. 답이 15초 안에 없는 변경은 ‘응답이 늦어지고 있어요.’로 끝내고 시트를 다시 쓸 수 있게 한다.
- 주차 기록의 답이 없을 때: ‘저장됐는지 확인하지 못했어요. 입력한 내용은 그대로 있어요. 다시 저장해 주세요.’
- 로그인 만료와 계정 삭제 완료는 로그인 화면에 남기고, 다음에 로그인하거나 체험을 시작하면 지운다.
- 등록·참여가 확인된 뒤 불러오지 못하면 등록 카드가 아니라 ‘주차 위치를 불러오지 못했어요’를 보인다. 내가 나가지 않았는데 공유 차량이 없어지면 등록 카드 위에 이유를 적는다.
- 공유 해제는 서버가 확인하면 바로 목록에서 빼고 이름과 함께 알린다.
- 로그아웃과 계정 삭제는 누른 자리의 글자로 진행을 보인다. 계정 삭제 실패는 사라지는 알림이 아니라 안내 상자로 남긴다.
- 이력은 최근 200건까지 불러온다. 가득 찬 목록에서 찾지 못하면 그 범위를 말한다.
- 안내 상자(`StatusNotice`)는 나타날 때 화면 낭독으로 읽는다.

## Source of truth
Active · 2026-11-06. Flutter Android/iOS and browser preview. Evidence: docs/PRD.md, ARCHITECTURE.md, DECISIONS.md, ROADMAP_AND_QA.md the user's physical-iPhone lock-screen/Dynamic Island captures, current Flutter browser captures, and Mobbin iOS reference screens inspected on 2026-11-04. Latest product direction: Google sign-in, one family vehicle per account, owner-issued invitation links/codes, and floor-number launcher icons. The 2026-11-11 simplification decisions (docs/DECISIONS.md) are reflected in the sections below.

## Brand
주디 (주차 어디?) · 가족과 공유하는 주차 위치 기록 앱. 앱 이름은 런처 라벨과 앱 안에서만 쓰고, 아이콘·위젯에는 적지 않는다. Calm, practical. 2026-11-04 사용자 선택: 담백하고 또렷하게, 정보와 버튼 위계 중심. Neutral canvas, borderless white cards, ink pill actions, one pale blue hero tint and blue highlights. The later 2026-11-04 request replaces all active green/lime styling with blue/slate while preserving the information and button hierarchy. Avoid noisy gradients, technical jargon, fake sync indicators and decorative statistics.

## Product goals
Find the current parking location immediately. Capture sign text or enter a location in one line, review it and save. Floor and zone selection is also available. Share only through authorized membership. No automatic location inference or paid OCR.

## Personas and jobs
Two to three family members sharing a car, often with one hand in a dim underground parking garage. Prioritize large text, predictable controls and clear save outcomes.

## Information architecture
Welcome/Google sign-in → register one new vehicle or join the owner's invitation → home, history, family, settings. A received invitation joins with one explicit tap on the first card after sign-in. Home opens parking form and, only after the first record, a widget guide banner. The guide dialog has only a close button and no settings link; iOS home-widget installation remains an explicit system action. Camera OCR fills editable suggestions. Family owns invitations and membership controls; the invite sheet leads with link sharing and never displays the raw code (코드 복사 copies it). Settings owns apartment configuration, device display and privacy.

## Design principles
Location first; one primary action per screen; explicit server confirmation; plain language for errors; distinguish local demo from connected account at all times. Owner principle (2026-11-11): prefer removing over adding; ease and intuitiveness come first.

## Visual language
2026-12-23 palette, taken from the launcher icon's parking pillar (supersedes the 2026-11-04 blue/slate values). Canvas #F5F3EC (pillar cream); navy ink #142D50 for text and the location sign; pillar blue #2457CE for primary buttons, focused fields, progress, toggles and the Material primary; deep blue #173D9B for the selected tab and the camera shortcut's icon; muted #56627A; hairline #E5E1D6; pale blue highlight #DCE6FB for the selected tab, the camera actions and guide step numbers; blue tint #E7EEFC for the shared-vehicle card and empty-state circles; info #EEF3FD for notices; soft #EFECE4 for secondary buttons and chips; signal yellow #FFCB47 only for the hazard stripe on the location sign and the 최근 badge; #C3CEE2 for supporting text on navy. Error colors remain #FFEDE7/#95452D. `test/chip_contrast_test.dart` checks every pair: ink ≥ 7:1 and muted and deep blue ≥ 4.5:1 on white, canvas, soft, tint, highlight and info; white on blue 6.3:1; white and #C3CEE2 on navy ≥ 7:1; ink on yellow ≥ 7:1. Cards are white with no border, 24–28px radius. Buttons are 18px rounded rectangles, chips 14px, fields 16px; the tab bar keeps its capsule and pill indicator. Only NotoSansKR Regular (400) and Bold (700) ship: page titles, the car name, buttons, chips and the location are Bold, body and supporting text Regular; nothing declares 500/600. Headlines, the home header, sheet titles and tab labels clamp text scaling at 1.3 so Korean words do not break mid-syllable. Small muted group labels sit on the canvas above grouped cards. Material rounded icons. No external image or font request required. Motion 180–250ms respecting reduced motion.

## Components
App theme owns colors. Home has a compact brand header with 48px refresh/profile controls and a small greeting. While loading, the refresh button keeps its white circle and shows the spinner inside the button; the location card has no spinner. The vehicle name, plate and apartment sit above the location. A single tinted location card shows the floor, zone/spot, optional note, plain author/time metadata and the primary record button in that order. The spot line is not drawn when no spot was saved, the card has no decorative P icon, and the author/time metadata is 14px at full ink. The quick-action row and recent-history list are removed from home; the bottom 주차 이력 tab owns history. The widget guide stays below the location card, only after the first record. The location semantic label (마지막 주차 위치 …) groups only the location; note and author/time remain accessible. Long configured labels or large text stack location values vertically. Rounded floating tab bar (NavigationBar on white, pale blue indicator) uses a 72px content height. Its outer SafeArea consumes the iOS bottom inset once, avoiding duplicate padding inside the capsule. Widget guide is a dismissable white card with one text button (추가 방법 보기), so it does not compete with recording. White record rows use circular floor badges; settings use group labels and grouped ActionRow cards. SheetDialog stays bottom-aligned on phones and centered from 760px; parking supplies a save/error footer without a location summary panel. Pin that footer only with sufficient available height and normal text size; short screens, keyboard insets and large text use one scrollable body. Parking uses 16px horizontal padding, separate 지상 F1–F5 and 지하 B1–B5 rows, and two six-choice zone rows A–F / 가–바. B6 and the memo input are removed from new entry; existing records and notes remain readable. Custom multi-character labels receive full-width rows. Other sheets keep their existing behavior. AlertDialog is for short confirmations. Sidebar appears only when width is at least 760px and height at least 520px. Consistent busy/error/disabled states. Home widgets use only the selected small square model: deep ink surface, a muted clock and saved-record timestamp at the top, large white floor on the left, zone and optional spot on the right, and a pale blue pill labelled 주차 기록 at the bottom. The pill opens the app’s existing parking form; the remaining surface opens home. No app name, floor selector, zone cycling, or direct-save control appears in this model. The selected reference is docs/design/square-widget-time-variants-2026-11-06/01-top-caption.png. Live Activity is a compact two-line location row with a visible 44pt end control; ending it preserves parking data. Compact Dynamic Island groups car and floor together on the leading side. Launcher variants put the floor label F1–F5 or B1–B6 inside the pin head, replacing user-facing color selection. On iPhone the floor launcher icon is a per-device settings switch that starts off; Android applies it automatically.

## Accessibility
Target WCAG AA. Minimum 48 logical-pixel hit targets, semantic labels on icon controls, visible keyboard focus, form labels and validation, scrollable forms, no color-only status. Allow text scaling and reduced motion.

## iOS footer spacing correction · 2026-11-06

The 320px / 1.3× review found crowded navigation labels and an oversized parking save area. Keep the four destination names and 72px navigation height, but use 12px outer horizontal margins, 8px bottom margin, a 28px corner radius, 22px icons and 11px labels with 1.2 line height. Keep the existing 1.3× label scale limit and consume the system safe area once. Use a light shadow (ink .07, blur 18, offset 4). The same component serves home, history, family and settings.

Parking group headings use 14px Bold and choices 15px Bold with 48px tap heights. Use 6px heading-to-choice spacing and 16px between groups; the sheet has no vehicle subtitle, so the body starts 16px below the title. Shorten the action to 주차 기록 저장 / 체험 기록 저장. Only the demo keeps a caption below it (이 기기에만 저장돼요., 8px gap); connected accounts show none. Use 12px footer padding above and below, plus the system bottom inset. Keep explicit server-confirmed save behavior, error feedback and draft preservation. Closing asks for confirmation only after a spot was typed or a photo was recognized, not after chip taps alone. On iPhone the spot field opens the numbers-and-punctuation keyboard. Other sheets share balanced header insets and bottom content padding.

Verification must render the bundled fonts and actual blurred shadows; Flutter test defaults disable shadow blur and produced a misleading hard grey band in the previous gallery. Inspect all four navigation tabs and representative sheets at 320px / 1.3× and a normal iPhone width. The captures are Flutter iOS layout checks, not native iOS runtime evidence.

## Responsive behavior
Mobile floating pill navigation below 760px; desktop white sidebar card and bounded 1056px content. Home content uses two columns only when its available width reaches 840px; location/actions lead, guide/history/family follow. Dialogs max 560px; forms scroll with keyboard. Support 320px phones and large text.

## Fixed app header · 2026-11-06

Keep the existing header (brand or page heading, greeting, refresh and profile controls; on history, family and settings the page heading is the tab name) outside the content scroll area on home, history, family and settings. The safe area remains above it, and the body starts below it so scrolling cannot cover the header. Preserve the initial spacing, bottom navigation, pull-to-refresh and tab-change scroll reset. The desktop sidebar keeps its existing position. Sheet titles already stay fixed and do not change.

The home action uses 주차 기록하기 so it stays on one line at 320px with 1.3× text. Verify real scroll movement with invariant header/control bounds across all four tabs at 320/393px, large text and a wide viewport; capture initial and scrolled views with bundled fonts and real shadows. Native iOS archive validation and TestFlight delivery follow after local checks.

## Interaction states
Explicit loading and retry; first-car empty state only after a successful load with zero vehicles; a failed first load shows a retry empty state (주차 위치를 불러오지 못했어요 / 다시 시도) instead; stalled requests end as errors after 12s (load) and 15s (save); no-record state; no-history search result; server error preserves draft; no save success before acknowledgment; camera rejection falls back to manual entry. Demo records persist locally under a separate key. Logout clears native snapshots; a same-user app restart keeps them. Only the sign-in button that was pressed shows progress. Error banners use one icon (error_outline) for every error; the generic copy is '연결이 원활하지 않아요. 잠시 후 다시 시도해 주세요.' Haptics: a selection click when a floor or zone chip changes in the parking sheet and a success haptic only after a confirmed save; nothing else vibrates.

## Content voice
Korean first. Short helpful sentences. Use '주차 기록', '가족 초대', '위치 확인'. Show device-local time with the exact hour and minute: on home and history, today and yesterday read 오늘 HH:mm / 어제 HH:mm, other days M월 d일 HH:mm, and other years yyyy년 M월 d일 HH:mm. First-car card copy is '가족 차에는 받은 초대로 참여해요.', or '가족 차의 주차 위치를 함께 봐요.' when an invitation was received (no forced line breaks). Never imply that a demo invite or local notification is real family synchronization/push.

## Implementation constraints
Flutter shared UI, Supabase production repository and isolated local demo repository. Secure native session storage. Native on-device OCR; no photo upload. Snapshot widgets show the saved parking record’s created_at (snapshot key updatedAt), labelled 기록; never describe it as a screen refresh or synchronization time. Use device local time with M월 d일 HH:mm 기록, including the year for records outside the current year. Widgets keep this format while the app uses the 오늘/어제 words above; the rule that a zone or spot value already ending in its unit (구역, 번) gets no second unit is the same in the app and the widgets. Missing or invalid times are identified explicitly, and demo snapshots retain a 체험 marker. macOS required for signed iOS/TestFlight verification. Plate uniqueness is enforced by the server at registration, with no separate availability step in the app (the server check still reveals only a boolean); membership requires an owner-issued invite. Icon changes follow confirmed parking state and run when the app is active: automatically on Android, and on iPhone only on devices where the per-device switch (off by default) is on, because iOS shows its own notice on every change. Never present an icon update or a widget instruction as successful home-widget installation.

## Open questions
- [x] App/widget identifiers and signing CI are connected. Internal TestFlight delivery is verified; physical-device installation remains unverified. Signing credentials and deployment receipts stay in private CI.
- [x] Dedicated Supabase Free Seoul project is connected. Hosted Auth/PostgREST/Realtime and server push paths have been tested; detailed account-specific evidence stays private.
- [ ] Owner: user supplies existing sender domain/SMTP details; agent connects and verifies authentication email delivery.
- [ ] Real parking-sign samples and physical-device camera, notification, widget and Live Activity observations remain needed.
- [x] Final native settings/icon captures and 19 connected-auth UI checks supplement the nine-screen browser audit. Selected-chip contrast and 320px intro wrapping were fixed and reverified.

## UI improvement plan · 2026-11-04

Initial scope: existing shared Flutter home and parking entry. User asked for UI improvement with Mobbin and chose a restrained, legible direction. That layout pass preserved the then-current palette. The later blue/slate request below supersedes palette preservation. Preserve the bundled NotoSansKR font, account/vehicle data, all action destinations, explicit demo notice, editable OCR suggestions and server-confirmed save behavior. The initial layout pass added no packages or backend/native changes.

| Observed problem | Change | Inspected Mobbin evidence |
| --- | --- | --- |
| Vehicle identity is small inside the location card while the greeting leads. | Compact header; name/plate/apartment beside a vehicle icon above location. Values lead within a single location card. Exact typography and vehicle identity placement are local design judgement. | [My BMW, iOS](https://mobbin.com/screens/cf22ee55-9841-41bd-a02e-6db812757746): compact vehicle header, status, then separate control groups. |
| Four secondary actions separate the current location from its record button; widget guide adds another filled action. | Put record directly below the location in its card; move the same four secondary actions into their own row; use text actions for the guide. | [My BMW, iOS](https://mobbin.com/screens/cf22ee55-9841-41bd-a02e-6db812757746) and [Tesla, iOS](https://mobbin.com/screens/230a86d8-9bf8-4815-b937-b5f541ba02fe): status and secondary control row are separate. [Waymo, iOS](https://mobbin.com/screens/3d8fcf1b-dce6-4520-b096-c87e569a5d08): location choice followed by one primary save action. |
| Parking confirmation/save scrolls away with the fields. | Optional bottom footer for parking summary/save; scroll fallback when vertical space is constrained. | [Waymo, iOS](https://mobbin.com/screens/3d8fcf1b-dce6-4520-b096-c87e569a5d08) and [Zocdoc, iOS](https://mobbin.com/screens/ddb98b00-78a2-49bf-aeb7-fb4eafc56dec): location choices with a separate lower save action. Zocdoc supplies structure only, not medical content or styling. |

Files: `lib/features/shell.dart`, `lib/features/parking_form.dart`, `lib/shared/components.dart`, layout regression tests, `scripts/design_qa.cjs` and `scripts/browser_qa.cjs`. Risks: long configured names, text scaling, keyboard height, shared sheets and missing accessibility metadata. Acceptance: format/analyzer/full Flutter tests, browser save and draft protection, 320/390px and desktop captures, short-screen/large-text/keyboard tests. iOS visual and native behavior verification still requires Mac/Xcode.

The car-art-led and multi-colored tile references were not adopted: the parking location is the app's primary information. Before/after captures are kept in local `docs/qa/ui-redesign/`; `scripts/design_qa.cjs` reproduces a fixed-clock local-demo comparison without live account data.

## Blue/slate color update · 2026-11-04

The user requested a color other than green. Use the Visual language tokens above in Flutter and the same slate ink/pale blue pair for native widget selections, registration controls and current launcher icons. Keep the floor-only icon labels, app-name-free widgets and 차자리 display name. Existing legacy icon identifiers remain compatible; do not rewrite stored vehicle data or platform identifiers.

Files: Flutter theme and its existing callsites, native widget/icon colors and their existing asset generators. Risks: insufficient small-text contrast and inconsistent native assets. Acceptance: color-pair contrast checks, format/analyzer, existing home/parking layout tests, browser captures at 320/390px and desktop, and native build validation in macOS CI. The color change preserves navigation, persistence and server-confirmed save behavior.


## Square widget selection · 2026-11-06

The user selected the first image in the latest timestamp variation set: [selected reference](docs/design/square-widget-time-variants-2026-11-06/01-top-caption.png). This supersedes the previous medium/large direct-entry widget UI. Preserve the blue/slate palette and the selected location/record-action hierarchy. iOS offers only systemSmall; Android requests a 2×2 model without user resizing. Android launcher cell dimensions can differ, so a square cell count does not guarantee identical pixel width and height on every launcher.

Implementation scope: iOS ParkingWidget view/configuration; Android ParkingWidget, RemoteViews layout/provider metadata and record timestamp formatter; Flutter app-link handling, existing parking form entry and widget guidance/settings. Keep legacy native save handlers and their secure-session guards compatible with cached older widgets, but expose no new direct-save opt-in. Existing users can revoke any earlier widget save permission. No schema, server, identifier, dependency, or Live Activity behavior changes.

Acceptance: the timestamp comes from the saved record; missing/invalid records and long labels stay readable; cold/warm carcar://parking opens one existing parking form only after a valid controller and vehicle are ready; carcar://home opens home; logout/session replacement cannot replay an old pending request; app saving still waits for server confirmation. Run Dart format, Flutter analyze/tests, Android resource/Kotlin build and timestamp/security checks. iOS compilation and native visual/tap validation require Mac/Xcode; local WSL checks must not be reported as those results. Existing medium/large iOS widgets may need replacement with the small widget after installing the new build.

## 주차 칸 아이콘 · 2026-12-25

현재 앱 아이콘이다. 위에서 내려다본 파란 차가 노란 주차선 두 줄 사이에 서 있다. 기본 아이콘에는 글자가 없고, 층수 아이콘 11종은 차 지붕에 F1–F5 또는 B1–B6를 흰색으로 쓴다. 층을 고르는 규칙은 이전과 같다.

- 색: 크림 바탕 #FBFAF6→#E9E5D8, 차 #3D76F5→#1C47B6, 유리 #1B3A68→#0D1F3A, 주차선 #F7B21A, 전조등 #FFD86B, 글자 #FFFFFF.
- 글자: Noto Sans KR Bold. 좌우는 글자 폭이 아니라 실제로 칠해지는 모양을 재어 지붕 가운데에 맞춘다. 중심은 위에서 59.8%, 대문자 높이는 아이콘의 약 22.1%다.
- Android: 둥근 마스크에 맞춰 주차선을 짧게 하고 그림을 0.9배로 그려, 108dp 캔버스의 가운데 72dp에 놓는다. 배경색은 #F3F0E6이다. 단색 레이어는 알파만 쓰므로 유리·전조등·층 글자를 투명하게 뚫고 주차선은 50% 농도로 둔다.
- 웹 maskable: 반지름 40% 안전 영역에 주차선 끝까지 들어오도록 0.8배로 그린다.
- 앱 안: `ParkingMark`가 `assets/brand/parking-mark.png` 위에 위치를 쓴다. 위치가 없으면 차만 보여 준다.
- 생성: `assets/launcher/generate.cjs`가 iOS·Android·웹·앱 안의 PNG와 SVG 원본, 해시 목록 `manifest.json`을 모두 만든다. `ios/Runner/LauncherIconSources/check.py`가 파일과 목록을 대조한다. `generate.swift`는 이전 기둥을 그리므로 실행하지 않는다.

## 주차 기둥 아이콘 · 2026-12-07

이전 디자인이다. 현재 아이콘은 위의 "주차 칸 아이콘 · 2026-12-25"를 따른다.

기본 아이콘은 주차 기둥에 P를 표시한다. 층수 아이콘 11종은 기둥의 같은 면에 F1–F5 또는 B1–B6를 표시한다. 기기 설정과 저장된 위치를 기준으로 아이콘을 선택하며, 자유 입력 문구에서 지원 층수를 확정할 수 없으면 기본 P를 사용한다. 앱과 위젯의 위치 영역은 저장된 문구를 보여 준다.

## 이전 핀 아이콘 디자인 · 2026-11-10

The user chose design direction A (자리 핀) from three icon studies. The launcher icon is a white map pin on brand blue #2563EB holding the car silhouette; the eleven floor icons keep the same pin and put the floor label (F1–F5, B1–B6) inside the pin head in brand blue. The in-app brand mark (`PinMark`) draws the same geometry, so the home header and desktop sidebar show the car pin by default and the parked floor as soon as a server-confirmed record exists; the launcher icon follows under its existing conditions (supported platform, active app, native success), so the two can differ briefly. Since 2026-11-11 an iPhone follows only while its per-device switch is on (default off), so there the header pin can show a floor while the launcher keeps the default pin. Only floors with a launcher icon appear in the header; otherwise the car pin stays. The 36px header label is decorative (about 8px); the location card remains the readable floor display and the mark's semantics carry the floor. Android 13+ themed icons get a separate monochrome layer with the label knocked out of the pin.

Tone: primary pill buttons, the profile control, focused field borders and progress indicators move from slate ink to brand blue; slate stays for text, chips, the tab bar icons and the snack bar. White on #2563EB is 5.17:1. Native widgets and Live Activity keep their slate/pale-blue scheme until a separate native pass. Generators: `ios/Runner/LauncherIconSources/generate.cjs` (default + floor pins for iOS, Android and web) and the hand-maintained Android adaptive vector; the Pillow floor generator was removed.

## 주차 기둥 팔레트와 표지판 카드 · 2026-12-23

The user asked for QA, a real-use analysis and a redesign with free choice of colour, with comfort of use first. Where this section differs from earlier ones (home header, location card, greeting, profile control, pills, palette), this section wins.

**Home.** The header is the car: the pillar mark, the vehicle name and one line with plate and apartment; refresh stays at the right. The greeting and the profile button are removed (the 설정 tab already goes there). The pillar mark shows the floor only when the launcher icon could (F1–F5, B1–B6), otherwise P: a whole written location is unreadable at that size. Before a car exists the header shows the 주디 brand. The last location is a navy sign card with a 6px hazard band inset at its foot (clear of the rounded corners), the same deep surface as the home widget. A one-line location is lettered at the largest step that fits (60/52/44px on one line, 40/34px on two, else 28px with no line limit, so it is always shown whole); floor-and-zone records show the floor at 64px. Caption 마지막 주차 위치, optional note, then time and author in #C3CEE2. Under it one row: 주차 기록하기 (labelled, primary, never wraps) and a 56px camera shortcut (표지판 바로 촬영) that opens the same sheet already photographing; the shortcut is hidden where on-device reading is unavailable. Then the family row and, after the first record, the widget guide.

**Record sheet.** The location field shows its value at 20px Bold with a one-tap clear button. 표지판 촬영 is a pale blue tonal button. While nothing is written, 최근에 주차한 곳 offers up to four distinct places from this car's history, newest first; places saved by floor read as one line (B2 C구역 24번), and B2 C24 is the same place. By floor, only places saved by floor are offered, because a written line cannot be split for sure, and the letters read from a photo take the block's place. By floor the block has no visible label, only one for a screen reader. One tap fills the field (by floor: floor, zone and number), the same tap takes it out, and it is not a draft that needs a discard confirmation. Typed words are never replaced by a chip (the chips hide once something is written), and a place picked this way gives way to the sign read from a photo instead of being joined to it. An emptied one-line form closes without a confirmation; a read photo or anything typed by floor still asks. Phone numbers and height limits read from a photo are not offered as a location. By floor, 지하 comes before 지상, and the two mode links share one row.

**Other screens.** Page titles are Bold. History marks the latest record with a yellow 최근 badge and finds records by the words shown on screen (C구역, 24번). 설정 → 우리 주차장 shows counts instead of the full floor and zone lists. The 차량 찾기 표시 sheet and the sign-in example (marked 예시) use the same navy sign. An off switch keeps a visible outline. An invitation opened during the demo says to end the demo and sign in, with a button that does it.

**Without signal.** The app keeps what this account last saw (vehicle, up to 30 records, family names) on the device and shows it at a cold start until the server answers; the server's answer replaces it, a confirmed permission failure and logout remove it, and another account never reads it. It is never counted as confirmed: when the load fails the error notice with retry adds 마지막으로 확인한 위치를 보여 드려요. Leaving a car removes it and its copy as soon as the server confirms. A widget tap opens the camera as soon as a car is known, without waiting for the refresh that resume starts, and a tap that arrives while no car can be loaded is dropped.

**Native.** The iOS widget and Live Activity and the Android widget use the same navy (#142D50), pale blue (#DCE6FB) and #C3CEE2; the launch canvas is #F5F3EC. Layouts, sizes and behaviour are unchanged.

Verification: `test/design_capture_test.dart` renders every screen with the bundled fonts and real shadows (`--dart-define=CAPTURE_DESIGN=true --dart-define=CAPTURE_DIR=…`); it is Flutter rendering under iOS layout settings, not an iOS runtime test. Captures of this pass are in `docs/qa/redesign-2026-12-23/`. Physical-device checks of the camera path, the widget and the Live Activity colours remain open, and App Store screenshots still show the previous design.

## 표지판 판별과 입력 다듬기 · 2026-12-24

The user reported that the design and the sign reading felt unstable in real use. Twenty garage scenes written out as OCR lines (`test/models_test.dart`, "garage clutter is not the location") showed the old picker choosing a number plate, 전기차 충전구역, a parking symbol's P, an exit sign or a speed limit in half of them. Where this section differs from 2026-12-23, this section wins.

**What a photo can offer.** Number plates (also the two-line kind), phone numbers, measurements, dates and clock times, and lines with no letter or digit are never offered. Garage notices (출구, 경차전용, 장애인 전용 주차구역, CCTV 촬영중, a bare P or 주차장 …) rank after every sign however large they are, are never filled in on their own, and are left out of the chips when a sign was found. When a photo holds only notices the field stays empty, the notice reads 위치 표지판을 찾지 못했어요, and the lines are offered as chips. A notice that still names a place keeps its whole wording and counts as a sign (소화전 옆 C24, 101동 입구, B2 출구 방향); 소화전 옆 alone does not. A notice word this family saved in two earlier records is a place again (동문 입구), but a saved bay number does not vouch for a notice (24 in B2 24 says nothing about CCTV 24 시간). A plate read as two lines is dropped only as a pair, so 103호 or 12가 on its own stays a place. Size, centrality and familiarity still order the signs.

**A second photo is a retake.** Its read replaces what the previous photo wrote; typed words are never touched. The one exception is a floor on one sign and a bay on another (B2, then C24, in either order), which add up floor first. Lines of the earlier photo stay as chips, one tap from coming back. A chip taken from a photo belongs to the photo and goes with the next retake; words typed in place of a photo line are typed words and stay. By floor and zone, what the chosen lines leave open (often the floor, on its own sign in a corner of the frame) is filled from the other signs in the photo.

**Checking the read.** The photo appears as a 64px thumbnail in the notice beside the read location and opens full screen with pinch zoom. It loads on its own: the read location never waits for it, and an older photo cannot replace a newer one.

**Fields.** A label floats inside the filled field. The theme has no outline, so the Material outline label sat across the edge of the fill and read as a rendering fault. A field without a label (history search) uses `labellessFieldPadding` to keep the same height.

**Number plate.** Registration checks the plate on the device with the server's rule (2–20 letters, digits or Hangul once spaces and hyphens are dropped) and names the slip under the field; a standard plate is sent as printed (123가4567 → 123가 4567). The server remains the judge of format and uniqueness.

**Android build.** The project now builds with the pinned Flutter 3.47.9: Gradle 8.14.3, Android Gradle Plugin 8.11.1, Kotlin 2.2.20. Before, `flutter build apk` stopped at Flutter's minimum-version check.

An independent review of this pass found eight defects in the first version of these rules (a unit number taken for half a plate, a bay beside a hydrant ranked as a notice, chip choices surviving a retake, among others); each has a regression test.

Verification on this pass: Flutter tests, analyzer and format on Linux; design captures; a debug APK build. Not run: any iOS build or device, the Android app on a device or emulator, and the camera on either platform. The reading rules are checked against written OCR lines, not against photographs.
