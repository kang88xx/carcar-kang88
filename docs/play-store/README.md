# Google Play 출시 준비 · 주디 (주차 어디?)

2026-12-25(KST) 작성. 대상은 Android 빌드 **1.0.5 (22)**, 패키지 `com.kang88.carcar`다. 이 앱은 App Store에만 공개되어 있고 Google Play에는 올린 적이 없다.

이 문서는 순서표다. 스토어 문구는 [listing-ko.md](listing-ko.md), 데이터 보안·앱 콘텐츠 답변은 [data-safety.md](data-safety.md), 테스터에게 보낼 안내는 [tester-guide.md](tester-guide.md)에 있다. Google 정책 문구는 문서 끝 [출처](#출처)의 공식 페이지를 2026-12-25에 직접 받아 인용했다. 공식 페이지에서 확인하지 못한 내용은 본문에 ‘확인 필요’ 또는 ‘기억 기반’이라고 적었다.

## 한 화면 요약

### 이 PC에서 끝난 것

- 출시용 AAB: `build/app/outputs/bundle/release/app-release.aab`. 층수 아이콘 스위치([4번](#출시를-막을-수-있는-것))를 넣어 2026-12-25 16:09에 다시 빌드했다. 이 파일 기준으로 확인한 값은 다음과 같다.
  - 버전 1.0.5, versionCode 22, targetSdk 36, minSdk 24(Android 7.0 이상).
  - 업로드 키(RSA 2048비트)로 서명되어 있다. 인증서 SHA-256은 `FC:14:F7:55:54:B5:65:75:B0:57:FA:BD:C8:56:35:41:05:BC:66:96:3F:79:57:63:4B:B5:4E:CC:0D:97:9D:F6`이다. 키 파일은 Git 밖 사용자 홈의 `.carcar-release\android\` 폴더에 있다.
  - 실제 Supabase 프로젝트 주소와 공개 키가 들어 있다. 체험 전용 빌드가 아니다.
  - 권한은 `INTERNET`, `POST_NOTIFICATIONS`, `ACCESS_NETWORK_STATE`, `WAKE_LOCK`, FCM 수신 권한(`com.google.android.c2dm.permission.RECEIVE`)과 앱 내부용 서명 권한 하나(`DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION`)뿐이다. 카메라·위치·광고 ID 권한은 없다.
- 등록 문구, 데이터 보안 답변, 테스터 안내문 초안(이 폴더).
- 그래픽: `docs/play-store/graphics/`에 아이콘 1장, 그래픽 이미지 1장, 휴대전화 스크린샷 6장(설명 없는 것과 있는 것 두 벌)이 있다. 스크린샷은 실제 Android 기기가 아니라 웹 빌드의 체험 모드 화면이다([graphics/README.md](graphics/README.md)).

**하지 않은 것:** Android 앱을 실기기나 에뮬레이터에서 한 번도 실행하지 않았다. 이 PC에서는 빌드와 Flutter 테스트만 돌렸다. Google 로그인 후 앱으로 돌아오는 동작, 표지판 인식, 위젯, 층수 아이콘, 가족 알림은 Android에서 확인되지 않은 상태다.

### 소유자만 할 수 있는 것

Play Console은 소유자의 Google 계정으로만 들어갈 수 있다. 아래는 전부 소유자가 직접 한다.

1. 개발자 계정 확인 또는 가입(최초 1회 US$25), 본인 확인, 기기 인증, 전화번호 인증.
2. 앱 만들기와 앱 콘텐츠 선언(개인정보처리방침, 로그인 세부정보, 광고, 콘텐츠 등급, 타겟층, 데이터 보안 등).
3. 스토어 등록정보 입력과 그래픽 업로드.
4. 비공개 테스트 트랙에 AAB 업로드, 검토 요청, 테스터 12명 이상 모집.
5. 14일 뒤 프로덕션 액세스 신청, 승인 후 프로덕션 출시.
6. 심사용 Google 테스트 계정 만들기(아래 [3단계](#3-내부-테스트로-실기기-확인)와 [4단계](#4-앱-콘텐츠-선언)).

### 일정 (2026-12-25 기준)

**“2027-01-08 공개”는 약속할 수 없다.** 01-08은 모든 것이 오늘 끝났을 때 프로덕션 액세스를 **신청**할 수 있는 가장 이른 날이다. 그 뒤에 Google 검토가 두 번 더 있다.

14일은 오늘부터가 아니라 **12번째 테스터가 참여(opt-in)한 날**부터 센다. 테스터는 비공개 테스트 버전이 Google 검토를 통과해 ‘게시됨’이 되어야 참여할 수 있다. 이날을 A라고 부른다.

| 단계 | 누가 정하나 | A = 12-25(오늘) | A = 12-28 | A = 2027-01-01 |
| --- | --- | --- | --- | --- |
| 비공개 테스트 게시 + 12명 참여 완료(A) | Google 검토 + 소유자·테스터 | 12-25 | 12-28 | 01-01 |
| 프로덕션 액세스 신청 가능(A+14일) | 규칙 | **01-08** | 01-11 | 01-15 |
| 프로덕션 액세스 검토 끝(보통 7일 이내) | Google | ~01-15 | ~01-18 | ~01-22 |
| 프로덕션 버전 검토 끝, 공개(몇 시간~7일) | Google | ~01-22 | ~01-25 | ~01-29 |

- 표의 ‘~’ 날짜는 공식 문서의 “보통 7일 이내”, “최대 7일 또는 예외적으로 그 이상”을 그대로 더한 추정이다. Google이 보장하는 날짜가 아니고 더 빨라질 수도, 늦어질 수도 있다.
- 오늘 안에 A를 만들기는 어렵다. 계정 인증, 앱 설정, 첫 검토, 테스터 12명의 참여가 모두 오늘 끝나야 한다. **현실적인 공개 시점은 2027년 1월 중순~하순이다.**
- 소유자가 줄일 수 있는 것은 A까지의 시간뿐이다. 오늘 계정과 앱 설정을 끝내고 검토를 요청한다. 검토를 기다리는 동안 테스터 15~20명의 Gmail 주소를 모은다. 링크가 나오면 같은 날 모두 참여하게 한다.
- 계정이 2023-11-13 이전에 만든 개인 계정이거나 조직 계정이면 이 규칙이 적용되지 않는다([계정 종류별 경로](#계정-종류별-경로)).

### 출시를 막을 수 있는 것

| # | 문제 | 가장 작은 해결 |
| --- | --- | --- |
| 1 | Android에서 앱을 실행해 본 적이 없다. Google 로그인이 앱으로 돌아오지 않으면 테스터도 심사자도 들어올 수 없다. | 테스터를 모으기 전에 내부 테스트 트랙으로 소유자 기기에서 먼저 확인한다([3단계](#3-내부-테스트로-실기기-확인)). |
| 2 | 계정 삭제 웹 링크가 약하다. 고객지원 페이지에 ‘계정과 기록 삭제’ 절은 있으나 앵커가 없고, 웹에서 요청하는 길은 “앱에 접근할 수 없으면 이메일로 문의” 한 문장뿐이다. Play는 앱을 다시 설치하지 않고도 삭제를 요청할 수 있는 웹 링크를 요구한다. | `site/support/index.html`의 해당 절에 `id="delete-account"`를 달고, 이메일로 삭제를 요청하는 방법·삭제되는 항목·남는 항목을 그 절에 적는다. 링크는 `https://kang88xx.github.io/carcar-kang88/support/#delete-account`가 된다. 자세한 문안은 [data-safety.md](data-safety.md#계정-삭제-링크). |
| 3 | 심사자가 로그인할 방법이 없다. Android에는 Google 로그인만 있다. 공식 요건은 “Google 로그인 등 다른 계정을 쓰는 경우 계정 정보를 전부 제공”이다. | 2단계 인증을 끈 심사 전용 Google 계정을 만들어 콘솔 ‘로그인 세부정보’에 넣는다([data-safety.md](data-safety.md#앱-액세스-로그인-세부정보)). |
| 4 | **해결(2026-12-25). 스위치를 넣어 다시 빌드한 AAB(16:09)가 준비되어 있다.** 이전 빌드는 층수 앱 아이콘을 사용자 동의 없이 자동으로 바꾼다. Google Play ‘사기성 행위’ 정책 2.1은 사용자가 알지 못하거나 동의하지 않은 홈 화면 아이콘 변경을 금지한다. 이 조항이 앱 자신의 아이콘에도 적용되는지는 공식 문서로 확인하지 못했다. | iPhone과 같은 설정 스위치(기본 꺼짐)로 바꿨다. AAB를 올리기 전에 다시 빌드한다. |
| 5 | 개인정보 처리 안내에 Android 쪽 설명이 없다. ML Kit이 진단·사용 통계를 Google로 보낸다는 내용, 개발자 이름, 전송 구간 암호화 설명이 빠져 있다. 제목도 ‘개인정보처리방침’이 아니다. | `site/privacy/index.html`에 문단 하나와 개발자 이름을 더한다([data-safety.md](data-safety.md#개인정보처리방침-보완)). |
| 6 | 새 개인 계정은 실제 Android 기기(Android 10 이상, 루팅 안 됨)로 기기 인증을 해야 한다. 한국 개인 개발자는 전화번호를 인증해야 하고 그 번호가 Google Play에 표시된다. | 소유자가 Android 기기를 준비한다. 공개되어도 되는 전화번호를 정한다. |

> **2026-12-25 추가:** 표의 2번과 5번은 저장소의 `site/` 원고에 반영했다(`site/support/index.html`의 `#delete-account` 절, `site/privacy/index.html`의 제목·ML Kit·HTTPS 문단). 아직 `main`에 올리지 않아 게시된 사이트는 그대로다. 게시한 뒤 주소가 열리는지 확인하고 콘솔에 넣는다. 개발자 이름 한 줄과 이메일 삭제 요청을 처리하는 절차는 소유자가 정한다.

4번과 5번은 공식 문구에 비춘 판단이다. Google이 실제로 거절한다는 뜻은 아니다. 1~3번은 해결하지 않으면 테스트나 심사가 진행되지 않는다.

## 12명·14일 규칙 (공식 문구)

출처는 [App testing requirements for new personal developer accounts](https://support.google.com/googleplay/android-developer/answer/14151465)다.

적용 대상:

> This article provides developers with personal Google Play Console accounts created after November 13, 2023 … Google Play requires personal developer accounts created after November 13, 2023, to test their apps before those apps are eligible for distribution on Google Play. Certain features in Play Console, such as Production (Test and release > Production) and Pre-registration (Test and release > Testing > Pre-registration), remain disabled until developers meet these testing requirements.

요건:

> Developers with personal accounts created after November 13, 2023, must run a closed test for their app with a minimum of 12 testers who have been opted in continuously for at least 14 days. When you meet these criteria, you can apply for production access on the Dashboard in Play Console to distribute your app on Google Play.

세는 방법:

> At least 12 testers must be opted in to your closed test when you apply for production access, and they must have been opted in continuously for the preceding 14 days.

> Testers who opt in, test for fewer than 14 days, and then opt out do not count toward the requirement. If a tester opts out and opts back in later, the 14 days must be consecutive to count toward the minimum requirement of 12 continuous opted-in testers.

신청 뒤:

> Review usually takes seven days or less, but can occasionally take longer. If your app requires additional testing, you may need to continue running your closed test. Reasons for required continued testing include having fewer than 12 opted-in testers or insufficient tester engagement during the testing period.

같은 페이지의 한국어판 문구는 “최소 14일 동안 지속적으로 참여하겠다고 선택한 최소 12명의 테스터를 대상으로 앱에 대한 비공개 테스트를 진행해야 합니다”이다. 한국어판 끝에는 AI 번역이 포함될 수 있다는 안내가 있으므로 영어판을 기준으로 삼는다.

이 문구에서 알 수 있는 것:

- 내부 테스트는 인정되지 않는다. 비공개 테스트(closed test)여야 한다.
- 설치나 사용 횟수가 아니라 참여(opt-in) 상태로 센다. 다만 “테스터 참여 부족”은 추가 테스트를 요구하는 사유다. 테스터가 실제로 써야 한다.
- 신청하는 시점에 12명이 각자 직전 14일을 연속으로 채우고 있어야 한다.

공식 문서가 말하지 않는 것(확인 필요): 14일을 시각 단위로 세는지 날짜 단위로 세는지, 대시보드에 인원·일수가 어떻게 표시되는지. 콘솔 대시보드의 ‘프로덕션 신청’ 버튼이 열리는 시점을 기준으로 삼는다.

## 계정 종류별 경로

소유자의 계정이 어떤 상태인지 모른다. 먼저 [Play Console](https://play.google.com/console)에 로그인해 아래에서 해당하는 줄을 찾는다.

| 계정 상태 | 12명·14일 규칙 | 할 일 |
| --- | --- | --- |
| 계정이 없다 | 개인 계정으로 가입하면 적용 | 가입한다. 18세 이상, 등록비 US$25(1회), 선불카드 불가. 본인 확인에 신분증을 요구할 수 있다. 본인 확인에 걸리는 시간은 공식 문서에 없다. 그 뒤 이 문서의 순서를 그대로 따른다. |
| 2023-11-13 이후에 만든 개인 계정 | 적용 | 이 문서의 순서를 그대로 따른다. |
| 2023-11-13 이전에 만든 개인 계정 | 적용 안 됨. 공식 문구: “These testing requirements do not apply to developers with personal accounts created before November 13, 2023.” | 프로덕션이 바로 열려 있다. 테스터 모집은 선택이다. 그래도 Android 실기기 확인이 안 된 앱이므로 비공개 테스트를 먼저 하길 권한다. 프로덕션 버전은 원하는 날짜보다 1주 이상 앞서 검토를 요청한다. |
| 조직 계정 | 요건 문서는 개인 계정만 대상으로 적고 있다 | 위와 같다. 새로 조직 계정을 만드는 것은 권하지 않는다. D-U-N-S 번호가 필요하고 발급에 최대 30일이 걸릴 수 있다. |

규칙이 적용되는지 확실하지 않으면 **테스트 및 출시 > 프로덕션**을 연다. 버전을 만들 수 없게 막혀 있고 대시보드에 프로덕션 신청 안내가 보이면 적용 대상이다.

새 개인 계정에 추가로 필요한 것:

- **기기 인증.** Play Console 홈의 ‘Android 휴대기기에 액세스할 수 있는지 확인’ 작업에서 QR 코드를 찍고, Play Console 모바일 앱에 계정 소유자로 로그인해 인증한다. 루팅하지 않은 Android 10 이상 실제 기기가 필요하다.
- **전화번호.** 공식 문구: “all personal accounts created by Korean developers must also provide and verify their developer phone number, which will be displayed on Google Play”. 본인 확인과 기기 인증이 끝나야 전화번호 인증을 할 수 있다.
- **공개되는 정보.** 개인 계정은 법적 이름, 국가, 개발자 이메일이 Google Play에 표시된다. 한국 개인 개발자는 전화번호도 표시된다.

## Play Console 순서

메뉴 이름은 한국어 도움말의 표기를 따랐다. 콘솔 화면의 실제 표기가 조금 다를 수 있다.

### 1. 계정 준비

1. Play Console에 로그인하거나 가입한다.
2. 홈에 남아 있는 인증 작업(본인 확인, 기기 인증, 이메일·전화번호 인증)을 모두 끝낸다.
3. **계정 관리 > 계정 세부정보**에서 개발자 이름, 개발자 이메일, 전화번호를 확인한다. 개발자 이메일은 스토어에 공개된다.

### 2. 앱 만들기

**앱 만들기**를 누르고 다음과 같이 넣는다.

| 항목 | 값 |
| --- | --- |
| 앱 이름 | `주디 (주차 어디?) - 주차 위치 기록` |
| 패키지 이름 | `com.kang88.carcar` (한 번 정하면 바꾸거나 다시 쓸 수 없다) |
| 기본 언어 | 한국어(ko-KR) |
| 앱 또는 게임 | 앱 |
| 무료 또는 유료 | 무료 |
| 연락처 이메일 | `<개발자 연락처 이메일>` |
| 선언 | 개발자 프로그램 정책, 미국 수출법 확인, Play 앱 서명 서비스 약관 동의 |

### 3. 내부 테스트로 실기기 확인

테스터를 모으기 전에 소유자 기기에서 먼저 확인한다. **앱 콘텐츠 선언(4단계)을 끝내기 전에 한다.** 내부 테스트는 앱 설정을 다 끝내지 않아도 올릴 수 있고, 그때는 검토 없이 몇 분 안에 받을 수 있다. 앱 설정을 모두 끝낸 뒤 첫 버전을 내부 테스트로 내면 검토를 먼저 거친다고 공식 문서에 적혀 있다(“If your app's first release roll-out is on an Internal test track, the submission must be reviewed before it can be published … Note: This does not apply to internal test apps that are not fully configured.”).

설정이 덜 된 앱은 첫 검토 전까지 Play에 임시 이름으로 보인다.

1. **테스트 및 출시 > 테스트 > 내부 테스트 > 새 버전 만들기**에서 AAB를 올린다. 첫 업로드에서 Play 앱 서명 안내가 나온다([6단계](#6-비공개-테스트-버전-만들기)).
2. **테스터** 탭에서 이메일 목록을 만들어 소유자의 Google 계정 하나만 넣는다.
3. 공유 가능한 링크로 참여해 설치한다.
4. 확인할 것: Google 로그인 후 앱으로 돌아오는가, 차량 등록과 주차 기록 저장, 표지판 촬영 인식, 홈 화면 위젯 추가와 갱신, 층수 아이콘(처음에는 바뀌지 않고, 설정에서 켜면 바뀌고, 끄면 기본 아이콘으로 돌아오는지), 차량 찾기 표시, 설정의 가족 알림 켜기, 계정 삭제.
5. 로그인이 되면 같은 기기에서 심사 전용 Google 계정으로도 로그인해 차량과 주차 기록을 만들어 둔다. 그 계정도 내부 테스트 이메일 목록에 넣어야 설치할 수 있다([data-safety.md](data-safety.md#앱-액세스-로그인-세부정보)).

**주의:** 내부 테스트에 참여한 계정은 비공개 테스트를 받을 수 없다. 공식 문구: “A user who opts into your app's internal test is no longer eligible to receive an open or closed test.” 12명에 들어갈 사람은 내부 테스트에 넣지 않는다. 소유자가 12명에 들어가려면 내부 테스트에서 먼저 나온다.

같은 AAB(versionCode 22)를 내부 테스트와 비공개 테스트에 함께 쓸 수 있다. 문제를 고쳐 다시 빌드하면 versionCode를 23 이상으로 올려야 한다.

### 4. 앱 콘텐츠 선언

**모니터링 및 개선 > 정책 및 프로그램 > 앱 콘텐츠**에서 한다. 답은 [data-safety.md](data-safety.md)에 있다. 비공개 테스트는 앱 설정을 끝내야 시작할 수 있다.

| 순서 | 항목 | 요약 |
| --- | --- | --- |
| 1 | 개인정보처리방침 | `https://kang88xx.github.io/carcar-kang88/privacy/` |
| 2 | 로그인 세부정보(앱 액세스) | 심사 전용 Google 계정과 영어 안내문. 계정과 비밀번호는 콘솔에만 넣는다. |
| 3 | 광고 | 아니요 |
| 4 | 콘텐츠 등급 | 설문 작성. 폭력·선정성 등 해당 없음. |
| 5 | 타겟층 및 콘텐츠 | 18세 이상 |
| 6 | 데이터 보안 | 수집함, 공유 안 함, 전송 중 암호화, 삭제 요청 가능 |
| 7 | 금융 기능 선언 | 금융 기능 없음 |
| 8 | 건강 앱 선언 | 건강 기능 없음 |
| 9 | 그 밖에 콘솔이 묻는 선언(정부 앱, 뉴스 앱, 광고 ID 등) | 모두 해당 없음. 광고 ID는 사용하지 않는다. |

타겟층 항목은 개인정보처리방침, 광고 선언, 로그인 세부정보를 먼저 끝내야 열린다. 7·8번은 금융·건강 기능이 없는 앱도 “없음”으로 내야 한다고 공식 문서에 적혀 있다. 9번의 항목 구성은 콘솔 화면에서만 확인할 수 있다(기억 기반).

### 5. 스토어 등록정보

**사용자 늘리기 > 앱 정보 > 기본 스토어 등록정보**에 [listing-ko.md](listing-ko.md)의 문구를 넣는다.

| 자료 | 규격 | 파일 |
| --- | --- | --- |
| 앱 아이콘 | 512×512, 32비트 PNG(알파 포함), 최대 1024KB | `graphics/icon-512.png` |
| 그래픽 이미지 | 1024×500, JPEG 또는 24비트 PNG(알파 없음) | `graphics/feature-graphic-1024x500.png` |
| 휴대전화 스크린샷 | 2~8장, JPEG 또는 24비트 PNG(알파 없음), 장당 최대 8MB, 각 변 320~3,840px, 긴 변이 짧은 변의 2.3배 이하 | `graphics/phone-1-home.png` ~ `phone-6-widget.png` 또는 `captioned-*` 한 벌 |

이 PC에서 파일 머리를 읽어 확인한 값: 아이콘 512×512 RGBA, 그래픽 이미지 1024×500 RGB, 스크린샷 12장 모두 1080×1920 RGB. 규격에 맞는다.

스크린샷은 Android 빌드의 실제 화면과 같아야 한다. 지금 파일은 웹 빌드의 체험 모드를 찍은 것이라 ‘체험 중’ 안내가 보이고, 설정의 ‘주차 층수 앱 아이콘’ 항목과 상태 표시줄이 없다. 내부 테스트로 실기기 화면을 확인한 뒤 실제 화면으로 바꾸는 것이 좋다. Apple 로그인 버튼, iPhone 화면 틀, Dynamic Island가 보이는 이미지는 쓰지 않는다.

카테고리와 연락처는 **사용자 늘리기 > 앱 정보 > 스토어 설정**에서 넣는다. 이메일은 필수다.

### 6. 비공개 테스트 버전 만들기

1. **테스트 및 출시 > 테스트 > 비공개 테스트 > 트랙 관리**를 연다. 기본으로 있는 비공개 트랙을 쓴다.
2. **국가/지역** 탭에서 대한민국을 추가한다. 국가 기준은 테스터의 Google Play 계정이 등록된 나라다.
3. **새 버전 만들기**를 누른다.
4. **Play 앱 서명.** 새 앱은 Google이 만든 앱 서명 키로 자동 등록된다. 기본값을 그대로 둔다. 우리가 가진 키는 업로드 키다.
5. `build/app/outputs/bundle/release/app-release.aab`(2026-12-25 16:09 빌드, 층수 아이콘 스위치 포함)를 올린다. 버전 이름은 자동으로 `1.0.5`가 된다.
6. 출시 노트는 [listing-ko.md](listing-ko.md#비공개-테스트-출시-노트)의 문구를 넣는다(언어별 500자 이내).
7. **다음**을 눌러 오류가 없는지 확인하고 저장한다.

업로드 키를 잃어버리면 Play Console에서 업로드 키 재설정을 요청할 수 있다. 그래도 키 파일과 비밀번호는 Git 밖에 따로 백업해 둔다.

Play 앱 서명 페이지의 앱 서명 키 지문은 지금 등록할 곳이 없다. Google 로그인은 브라우저에서 Supabase를 거치므로 지문을 쓰지 않는다. 다만 Firebase API 키에 Android 앱 제한(패키지 이름 + SHA-1)이 걸려 있다면 Play 앱 서명 키의 지문을 추가해야 가족 알림이 동작한다(확인 필요). 새 앱은 지문이 최대 3개다.

### 7. 테스터 목록

테스터는 **12명이 아니라 15~20명**을 모은다. 중간에 빠지는 사람이 생겨도 12명을 지키기 위해서다. 이 숫자는 Google의 요건이 아니라 여유분이다.

1. 테스터에게 **Android 휴대폰의 Play 스토어에 로그인된 Google 계정 주소**를 받는다.
2. 비공개 테스트 **테스터** 탭 > **이메일 목록 만들기**에서 목록을 만들고 주소를 쉼표로 구분해 넣는다.
3. 의견을 받을 URL 또는 이메일 주소를 넣는다. 테스터 참여 페이지에 표시된다.
4. **변경사항 저장**을 누른다.

Google 그룹스를 쓸 수도 있다(`이름@googlegroups.com`). 이 경우 테스터가 그룹에 먼저 가입해야 참여할 수 있다. 사람 수가 적고 주소를 직접 받을 수 있으므로 이메일 목록이 더 간단하다.

### 8. 검토 요청

1. **게시 개요**를 연다.
2. 검토 대기 중인 변경사항(비공개 테스트 버전, 스토어 등록정보, 앱 콘텐츠)을 확인하고 **전송하여 검토받기**를 누른다. 한국어 도움말은 이 버튼을 ‘전송하여 검토받기’와 ‘검토를 위해 전송’ 두 가지로 적고 있다. 화면에 보이는 쪽을 누른다. 누르지 않으면 검토가 시작되지 않는다.
3. 앱 상태가 ‘검토 중’에서 ‘비공개 테스트’로 바뀔 때까지 기다린다.

검토 기간에 대한 공식 문구는 “For certain developer accounts, we'll take more time to thoroughly review your app … review times of up to seven days or longer in exceptional cases”다. 첫 게시 뒤 테스트 링크가 열리기까지 몇 시간이 더 걸릴 수 있다.

거절되면 사유를 고쳐 다시 **전송하여 검토받기**를 누른다. 거절 뒤에는 자동으로 다시 검토되지 않는다.

### 9. 참여 링크 공유

1. 비공개 테스트 **테스터** 탭에서 **공유 가능한 링크 복사**를 누른다. 참여 링크는 앱 상태가 ‘게시됨’일 때만 보인다.
2. [tester-guide.md](tester-guide.md)의 `<opt-in 링크>` 자리에 넣어 테스터에게 보낸다.
3. 테스터가 각자 링크에서 참여를 눌러야 한다. 목록에 주소를 넣은 것만으로는 참여한 것이 아니다.
4. 테스터는 Play 스토어 검색으로는 앱을 찾을 수 없다. 반드시 링크로 들어온다.
5. **12번째 사람이 참여한 날짜를 적어 둔다.** 그날이 A다.

### 10. 14일 동안

[하루 한 번 확인](#하루-한-번-확인)을 따른다. 문제를 고치면 versionCode를 올린 새 AAB를 같은 비공개 트랙에 올린다. 테스터는 다시 참여할 필요가 없고 앱이 자동으로 갱신된다.

### 11. 프로덕션 액세스 신청 (A+14일)

1. **대시보드**에서 **프로덕션 신청**을 누른다.
2. 세 부분의 질문에 답한다([아래](#프로덕션-액세스-신청-답변-준비)).
3. **적용**을 눌러 제출한다. 중간에 페이지를 나가면 저장되지 않는다.
4. 결과는 계정 소유자에게 이메일로 온다. 보통 7일 이내다.

**신청하고 승인될 때까지 테스터를 내보내지 않는다.** “12명 미만”은 추가 테스트를 요구하는 사유다.

### 12. 프로덕션 출시

1. 승인되면 **테스트 및 출시 > 프로덕션**이 열린다.
2. **국가/지역** 탭에서 대한민국을 추가한다.
3. **새 버전 만들기**에서 비공개 테스트에서 확인한 AAB를 **라이브러리에서 추가**한다.
4. 출시 노트를 넣고 **프로덕션 출시 시작**을 누른다.
5. **게시 개요**에서 **전송하여 검토받기**를 누른다.
6. 검토를 통과하면 자동으로 공개된다. Google은 제출과 공개 사이에 1주 이상 여유를 두라고 권한다.

공개 시각을 직접 고르는 ‘관리형 게시’는 공식 문서에 “앱을 처음 게시할 때는 사용할 수 없다”고 적혀 있다. 같은 문서는 출시 시점을 맞추려면 비공개 테스트 트랙에 먼저 게시하라고 권한다(“If you want to use managed publishing for your product launch, we strongly recommend publishing your app to a closed testing track first”). 그러므로 비공개 테스트가 게시된 뒤에는 쓸 수 있을 것으로 보인다. 게시 개요 화면에 관리형 게시 스위치가 있는지 직접 본다(확인 필요).

공개된 뒤에는 `site/index.html`에 Google Play 링크를 더하고, 고객지원 페이지의 “기기 모델과 iOS 버전” 문구를 Android도 포함하도록 고친다.

## 하루 한 번 확인

14일 동안 매일 5분이면 된다.

1. **참여 인원.** 비공개 테스트 화면과 대시보드에서 참여한 테스터가 12명 이상인지 본다. 숫자를 날짜와 함께 적어 둔다.
2. **대화방.** 테스터 대화방에 올라온 문제와 의견을 날짜, 기기, 내용, 조치로 정리해 둔다. 프로덕션 신청 때 의견 요약과 수집 방법을 적어야 한다.
3. **Play 의견.** **모니터링 및 개선 > 평점 및 리뷰 > 테스트 의견**에 비공개 의견이 왔는지 본다.
4. **비정상 종료.** 사전 출시 보고서와 비정상 종료 화면을 본다.
5. **받은편지함.** 계정 소유자 메일에 Google Play의 정책 안내나 거절 메일이 왔는지 본다.
6. **사용 독려.** 4~5일에 한 번 테스터에게 주차할 때 한 번씩 기록해 달라고 부탁한다.

Supabase 무료 프로젝트는 사용량이 적으면 일시정지될 수 있다. 테스트 기간에 로그인이 갑자기 안 되면 Supabase 대시보드부터 확인한다.

## 테스터가 12명 아래로 내려가면

- 참여를 취소한 사람은 인원에서 빠진다. 다시 참여해도 14일을 처음부터 연속으로 채워야 한다.
- 신청 시점에 12명이 각자 직전 14일을 채우고 있어야 한다. 한 명이 모자라면 새로 들어온 사람이 14일을 채우는 날까지 신청이 밀린다. 이 계산은 공식 문구를 풀어 쓴 것이고, 실제 판정은 콘솔이 한다.
- 그래서 처음부터 15~20명이 **같은 날** 참여하게 한다. 빠진 사람이 생기면 그날 바로 새 사람을 넣는다.
- 테스터가 앱을 지우는 것과 테스트에서 나가는 것은 다르다. 요건은 참여 상태다. 그래도 지우지 말고 계속 쓰도록 부탁한다.
- 이메일 목록에서 주소를 지우거나 트랙을 일시중지하지 않는다.
- 신청이 거절되거나 추가 테스트를 요구받으면 안내받은 사유를 고치고 비공개 테스트를 계속한 뒤 다시 신청한다.

## 프로덕션 액세스 신청 답변 준비

질문 구성은 공식 문서에 있는 그대로다. 답은 테스트에서 실제로 있었던 일만 적는다. 없던 의견이나 수정 사항을 지어내지 않는다.

**1부 · 비공개 테스트 정보**

| 질문 | 준비할 것 |
| --- | --- |
| 테스터 모집이 얼마나 쉬웠는가(선택형) | 실제로 겪은 대로 고른다. |
| 테스터가 모든 기능을 썼는가 | [tester-guide.md](tester-guide.md)의 다섯 가지 중 누가 무엇을 해 봤는지 대화방 기록에서 센다. |
| 테스터의 사용이 실제 사용자의 예상 행동과 같았는가, 차이는 무엇인가 | 예: 실제 사용자는 주차할 때마다 기록하지만 테스터는 며칠에 한 번 기록했다. 실제와 다른 점을 그대로 적는다. |
| 받은 의견 요약과 수집 방법 | 매일 정리한 기록을 요약한다. 수집 방법은 대화방과 Play 테스트 의견이다. |

**2부 · 앱 정보**

| 질문 | 초안 |
| --- | --- |
| 타겟층 | 아파트 지하주차장처럼 주차 자리가 매번 바뀌는 곳에 차를 세우는 한국의 성인 운전자와, 차 한 대를 함께 쓰는 가족. |
| 앱이 주는 가치 | 주차 기둥 표지판을 찍거나 한 줄로 적어 마지막 주차 위치를 남긴다. 초대한 가족이 같은 위치와 기록한 사람·시각을 본다. 홈 화면 위젯으로 앱을 열지 않고 확인한다. GPS 추적, 광고, 결제가 없다. |
| 첫해 예상 설치 수(선택형) | 가장 낮은 구간을 고른다. 홍보 계획이 없는 개인 앱이다. |

**3부 · 프로덕션 준비 상태**

| 질문 | 준비할 것 |
| --- | --- |
| 테스트에서 알게 된 것으로 무엇을 바꿨는가 | 테스트 중 올린 새 버전의 versionCode와 고친 내용을 적는다. 바꾼 것이 없으면 없다고 적고 이유를 쓴다. |
| 준비됐다고 판단한 근거 | 테스트 기간의 비정상 종료 여부, 다섯 가지 기능이 Android 기기 몇 대에서 확인됐는지, 같은 앱이 App Store에 2026-11부터 공개되어 있다는 점. |

## 확인 필요 목록

| # | 내용 | 확인하는 곳 |
| --- | --- | --- |
| 1 | 소유자 계정의 종류와 생성일, 12명·14일 규칙 적용 여부 | Play Console |
| 2 | Android 실기기 동작 전체 | 내부 테스트 |
| 3 | Firebase에 `com.kang88.carcar` Android 앱이 등록되어 있는지, API 키 제한에 Play 앱 서명 지문이 필요한지 | Firebase·Google Cloud 콘솔 |
| 4 | 서버에 FCM 발송 자격(`FCM_SERVICE_ACCOUNT_JSON`)이 설정되어 Android로 알림이 실제로 가는지 | Supabase, 실기기 |
| 5 | Google OAuth 동의 화면이 ‘프로덕션’ 상태인지(테스트 상태면 등록된 사용자만 로그인된다) | Google Cloud 콘솔 |
| 6 | 14일 계산 방식과 대시보드의 인원·일수 표시 | Play Console |
| 7 | 앱 콘텐츠 페이지에 실제로 나오는 선언 목록, 콘텐츠 등급 설문과 데이터 보안 양식의 정확한 문항 | Play Console |
| 8 | 관리형 게시 스위치가 비공개 테스트 게시 뒤에 열리는지 | Play Console 게시 개요 |
| 9 | 층수 아이콘 자동 변경이 사기성 행위 정책 2.1에 해당하는지 | 공식 판단 근거 없음. 2026-12-25 소스에서 스위치(기본 꺼짐)로 바꿔 재빌드한 AAB부터는 자동 변경이 없다. |
| 10 | Supabase 실제 로그 내용과 보관 설정(App Store 신고 때부터 남아 있는 항목) | Supabase 대시보드 |

## 출처

모두 2026-12-25(KST)에 직접 받아 읽었다. Google 고객센터 주소는 `?hl=en`으로 받았고, 메뉴의 한국어 표기는 같은 문서의 `?hl=ko`에서 가져왔다.

Play Console 고객센터

- 새 개인 개발자 계정의 앱 테스트 요구사항: https://support.google.com/googleplay/android-developer/answer/14151465
- 공개·비공개·내부 테스트 설정: https://support.google.com/googleplay/android-developer/answer/9845334
- 앱 만들기 및 설정(글자 수 제한 포함): https://support.google.com/googleplay/android-developer/answer/9859152
- 앱 대시보드에서 앱 설정: https://support.google.com/googleplay/android-developer/answer/9859454
- 검토를 위한 앱 준비(앱 콘텐츠): https://support.google.com/googleplay/android-developer/answer/9859455
- 검토용 로그인 세부정보 요건: https://support.google.com/googleplay/android-developer/answer/15748846
- 버전 준비 및 출시: https://support.google.com/googleplay/android-developer/answer/9859348
- 앱 변경사항 검토·게시 시점 관리(게시 개요, 관리형 게시): https://support.google.com/googleplay/android-developer/answer/9859654
- 앱 게시(상태, 검토 기간): https://support.google.com/googleplay/android-developer/answer/9859751
- 국가/지역별 배포: https://support.google.com/googleplay/android-developer/answer/7550024
- Play 앱 서명 사용: https://support.google.com/googleplay/android-developer/answer/9842756
- Play Console 시작하기(등록비, 계정 유형): https://support.google.com/googleplay/android-developer/answer/6112435
- 개발자 계정 유형 선택: https://support.google.com/googleplay/android-developer/answer/13634885
- 개발자 계정 생성에 필요한 정보: https://support.google.com/googleplay/android-developer/answer/13628312
- 개발자 신원 정보 확인: https://support.google.com/googleplay/android-developer/answer/10841920
- 새 개발자 계정의 기기 인증 요구사항: https://support.google.com/googleplay/android-developer/answer/14316361
- 특정 국가/지역 배포 요건(한국 포함): https://support.google.com/googleplay/android-developer/answer/6223646
- 미리보기 자료(아이콘, 그래픽 이미지, 스크린샷 규격): https://support.google.com/googleplay/android-developer/answer/9866151
- 카테고리와 태그 선택: https://support.google.com/googleplay/android-developer/answer/9859673
- 콘텐츠 등급 요건과 설문: https://support.google.com/googleplay/android-developer/answer/9859655
- 콘텐츠 등급 정책: https://support.google.com/googleplay/android-developer/answer/9898843
- 타겟층 및 앱 콘텐츠 설정: https://support.google.com/googleplay/android-developer/answer/9867159
- 데이터 보안 섹션 정보 제공: https://support.google.com/googleplay/android-developer/answer/10787469
- 앱 계정 삭제 요건: https://support.google.com/googleplay/android-developer/answer/13327111
- 사용자 데이터 정책: https://support.google.com/googleplay/android-developer/answer/10144311
- 사기성 행위 정책: https://support.google.com/googleplay/android-developer/answer/9888077
- 금융 기능 선언: https://support.google.com/googleplay/android-developer/answer/13849271
- 건강 앱 선언: https://support.google.com/googleplay/android-developer/answer/14738291
- 광고 ID: https://support.google.com/googleplay/android-developer/answer/6048248
- 타겟 API 수준 요건: https://support.google.com/googleplay/android-developer/answer/11926878

SDK 데이터 공개 안내

- ML Kit Android SDK: https://developers.google.com/ml-kit/android-data-disclosure
- Firebase Android SDK: https://firebase.google.com/docs/android/play-data-disclosure

앱 자체 사이트(저장소 `site/`와 같은 내용임을 확인)

- https://kang88xx.github.io/carcar-kang88/
- https://kang88xx.github.io/carcar-kang88/privacy/
- https://kang88xx.github.io/carcar-kang88/support/

공식 페이지로 확인하지 못해 기억에 기대어 쓴 내용은 다음뿐이다. 콘솔 화면에서 확인한 뒤 따른다.

- 앱 콘텐츠 페이지에 정부 앱·뉴스 앱·광고 ID 선언이 따로 나온다는 것.
- 콘텐츠 등급 설문의 카테고리 이름과 문항, 데이터 보안 양식의 계정 생성 방식·삭제 관련 문항의 정확한 문구.
- 대시보드가 참여 인원과 일수를 숫자로 보여 준다는 것.
- 제3자 사이트의 경험담(검토가 실제로 며칠 걸렸다는 글 등)은 쓰지 않았다.
