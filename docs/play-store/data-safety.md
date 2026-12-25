# 데이터 보안·앱 콘텐츠 답변

2026-12-25 작성. Android 빌드 1.0.5 (22)의 코드와 병합된 매니페스트, [App Store 개인정보 답변](../app-store/privacy-answers.md), Google의 공개 안내에 근거했다. 입력 위치는 **모니터링 및 개선 > 정책 및 프로그램 > 앱 콘텐츠**다.

읽기 전에 알아 둘 것:

- 양식의 답이 정확한지는 개발자가 책임진다. Google은 검토에서 정확성을 확인해 주지 않는다고 공식 문서에 적고 있다. 제출 전에 소유자가 이 문서를 읽고 동의해야 한다.
- 코드로 확인하지 못한 답에는 **확인 필요**라고 적었다.
- 양식의 문항 문구는 공식 도움말에 있는 것만 인용했다. 화면의 문구가 다르면 화면을 따른다.
- 실제 Supabase 프로젝트의 로그와 보관 설정은 열어 보지 않았다. App Store 신고 때부터 남아 있는 항목이다.
- 계정·비밀번호·키는 이 문서에 넣지 않는다.

## 데이터 보안 양식

### 1. 데이터 수집 및 보안

| 문항 | 답 | 근거 |
| --- | --- | --- |
| 앱이 필수 사용자 데이터 유형을 수집하거나 공유하나요? | **예** | 로그인하면 계정과 주차 기록을 Supabase에 저장한다. 체험 모드가 있어도 ‘수집 안 함’이 아니다. |
| 수집하는 모든 사용자 데이터가 전송 중에 암호화되나요? | **예** | `lib/main.dart`는 `https`가 아닌 서버 주소를 거부한다. ML Kit과 Firebase는 Google의 SDK 안내에 HTTPS 전송이라고 적혀 있다. |
| 사용자가 데이터 삭제를 요청할 방법을 제공하나요? | **예** | 앱의 설정 → 개인정보와 계정 → 계정 삭제. 웹 링크는 [아래](#계정-삭제-링크). |

### 2. 계정 생성과 삭제

공식 요건: 앱에서 계정을 만들 수 있으면 (1) 앱 안에 삭제 경로가 있어야 하고 (2) 삭제를 요청할 수 있는 웹 링크를 데이터 보안 양식에 넣어야 한다. Google 로그인 같은 SSO로 만드는 계정도 앱 계정이다. 계정 없이 일부 기능을 쓸 수 있어도 요건은 그대로다.

| 문항(화면 문구는 확인 필요) | 답 |
| --- | --- |
| 앱에서 계정을 만들 수 있는가 | **예.** 첫 Google 로그인 때 주디 계정이 만들어진다. 생성 방식을 고르는 문항이 나오면 OAuth(외부 계정 로그인)에 해당하는 것을 고른다. 아이디·비밀번호 방식은 없다. |
| 계정 삭제 URL | `https://kang88xx.github.io/carcar-kang88/support/#delete-account` — 저장소 `site/` 원고에는 이 절이 있다(2026-12-25). **게시된 사이트에는 아직 없으므로** `main`에 올려 게시한 뒤에 넣는다([아래](#계정-삭제-링크)). |
| 계정을 삭제하지 않고 일부 데이터만 삭제를 요청할 수 있는가 | **아니요.** 앱에 주차 기록을 하나씩 지우는 기능이 없다(`lib/core/repository.dart`에서 삭제 호출은 계정 삭제와 차량 나가기뿐이다). |

### 3. 수집하는 데이터 유형

여덟 가지 모두 **수집함 / 공유 안 함 / 임시 처리 아님**으로 답한다.

| # | Play 유형 | 주디의 실제 데이터 | 필수·선택 | 목적 | 코드 근거 |
| --- | --- | --- | --- | --- | --- |
| 1 | 개인 정보 → 이름 | 가족에게 보이는 이름, Google이 돌려주는 프로필 이름 | 필수 | 앱 기능, 계정 관리 | `profiles.nickname`, Google 로그인 범위 `openid email profile` |
| 2 | 개인 정보 → 이메일 주소 | 로그인한 Google 계정의 이메일 | 필수 | 앱 기능, 계정 관리 | Supabase Auth |
| 3 | 개인 정보 → 사용자 ID | Supabase 사용자 ID, Google 계정 식별자, 차량 구성원·작성자 ID | 필수 | 앱 기능, 계정 관리 | `auth.users`, `vehicle_members.user_id`, `parking_records.created_by` |
| 4 | 위치 → 정확한 위치 | 직접 적은 아파트 이름과 층·구역·번호, 위치 문구. **GPS가 아니다.** | 필수 | 앱 기능 | 판단 항목 A |
| 5 | 앱 활동 → 기타 사용자 제작 콘텐츠 | 차량 별명, 차량 번호, 아파트 이름, 주차 위치 문구, 메모 | 필수 | 앱 기능 | `vehicles`, `apartments`, `parking_records` |
| 6 | 앱 활동 → 앱 상호작용 | 로그인·서버 요청 기록(Supabase 로그), 글자 인식 사용 이벤트(ML Kit) | 필수 | 분석, 사기 방지·보안·규정 준수 | Supabase 공식 문서, ML Kit 안내 |
| 7 | 앱 정보 및 성능 → 진단 | 글자 인식의 처리 시간과 오류 코드(ML Kit), 서버 함수의 상태·오류·실행 시간 | 필수 | 분석 | ML Kit 안내, Supabase 공식 문서 |
| 8 | 기기 또는 기타 ID | 앱 설치 UUID, 알림을 켠 기기의 FCM 토큰, Firebase 설치 ID, ML Kit의 설치별 식별자 | 필수 | 앱 기능, 분석 | `device_settings.installation_id`, `private.push_devices.token`, SDK 안내 |

**필수·선택.** 공식 문서는 “로그인해야만 수집되고 로그인 없이도 앱을 쓸 수 있는 데이터”를 선택의 예로 든다. 주디에는 로그인 없는 체험 모드가 있어 1~5번을 ‘선택’으로 답할 여지가 있다. 그래도 서버 저장과 가족 공유라는 주 기능에 로그인이 필요하므로 **필수**로 답한다. 낮춰 답하는 것보다 안전하다.

**공유 안 함의 근거.** 공식 정의에서 공유는 제3자 조직에 넘기는 것이다. 다음은 공유로 신고하지 않는다고 적혀 있다.

- 개발자를 대신해 처리하는 서비스 제공자에게 넘기는 것. Supabase(인증·DB)와 Firebase Cloud Messaging(알림 전송)이 여기에 해당한다.
- 사용자가 직접 시작했고 공유될 것을 예상하는 전달. 초대한 가족이 같은 차량의 위치를 보는 것이 여기에 해당한다. 가족은 ‘조직’도 아니다.
- ML Kit은 Google 안내에 “ML Kit does not transfer this data to third-parties”라고 적혀 있다.

**수집하지 않는 것.**

| 데이터 | 답 | 근거 |
| --- | --- | --- |
| 사진·동영상 | 수집 안 함 | 사진은 기기 안의 인식기에만 넘긴다. 업로드 호출이 없다. 공식 문서는 기기 안에서만 처리하는 데이터는 신고 대상이 아니라고 적고 있다. |
| GPS 등 기기 위치 | 수집 안 함 | 위치 권한이 매니페스트에 없다. |
| 연락처, 캘린더, 문자, 통화 기록, 파일 | 수집 안 함 | 해당 권한과 코드가 없다. |
| 금융·결제 정보, 건강 정보 | 수집 안 함 | 결제·건강 기능이 없다. |
| 광고 ID | 수집 안 함 | 병합된 매니페스트에 `AD_ID` 권한이 없다. 광고·분석 SDK가 `pubspec.yaml`과 `android/app/build.gradle.kts`에 없다. |
| 설치된 앱 목록, 웹 기록, 검색 기록 | 수집 안 함 | 이력 검색은 앱 안의 표시 필터다. |
| 비정상 종료 로그 | 수집 안 함 | Crashlytics 등 수집 SDK가 없다. Play가 자체 수집하는 비정상 종료 정보는 앱의 수집이 아니다. |
| 문의 이메일 | 양식 대상 아님 | 사용자가 자기 메일 앱으로 보내는 것이고 앱이 전송하지 않는다. 개인정보 처리 안내에는 적혀 있다. |

### 4. 판단이 필요한 세 가지

App Store 신고와 기준이 달라 보일 수 있는 항목이다. 권장안을 적었고, 소유자가 정한다.

| | 항목 | 권장 | 이유 |
| --- | --- | --- | --- |
| A | 직접 적은 주차 위치를 ‘정확한 위치’로 신고할지 | **신고한다(확인 필요)** | App Store에서 같은 데이터를 Precise Location으로 신고했다. Play의 정의는 “3㎢ 미만 범위의 사용자 또는 기기의 물리적 위치”이고 예시는 위치 권한과 IP 추정이다. 직접 적은 글이 여기에 드는지는 공식 문서에 없다. 신고하면 스토어에 ‘위치 수집’으로 보인다. 신고하지 않기로 하면 5번(기타 사용자 제작 콘텐츠)만 남긴다. |
| B | 서버 로그의 IP에서 나오는 도시·국가를 ‘대략적인 위치’로 신고할지 | **신고하지 않는다** | 공식 FAQ는 IP 주소를 “실제 쓰임에 따라” 신고하라고 하고, 위치를 알아내는 데 쓸 때 위치로 신고하라고 예를 든다. 주디는 IP로 위치를 알아내지 않는다. App Store에서는 보수적으로 Coarse Location을 신고했으므로 맞추고 싶으면 추가한다. |
| C | 차량 번호를 ‘개인 정보 → 기타 정보’로도 신고할지 | **5번에만 넣는다** | 차량 번호는 사용자가 적는 차량 정보다. 더 보수적으로 가려면 ‘기타 정보’를 추가하고 목적을 앱 기능으로 답한다. |

### 5. SDK가 보내는 데이터

데이터 보안 양식은 앱에 든 SDK가 보내는 데이터도 포함한다. Google의 SDK 안내에서 확인한 내용이다.

**ML Kit 글자 인식(`com.google.mlkit:text-recognition-korean:16.0.1`, 번들 모델).** 사진과 읽은 글자는 기기 밖으로 나가지 않는다. 그러나 SDK가 다음을 Google로 보낸다고 안내에 적혀 있다. 모두 “diagnostics and usage analytics” 용도다.

- 기기 정보(제조사, 모델, OS 버전), 앱 정보(패키지 이름, 앱 버전)
- 설치별 식별자(“Per-installation identifiers that are not intended to uniquely identify a user or physical device”)
- 성능 지표(지연 시간 등), API 설정, 입력·출력 크기, 이벤트 종류, 오류 코드

이 때문에 6·7·8번에 ‘분석’ 목적이 들어간다. 앱에 분석 SDK를 따로 넣은 것은 아니다. 이 전송을 끄는 설정은 찾지 못했다(확인 필요).

**Firebase Cloud Messaging(`com.google.firebase:firebase-messaging:26.0.1`).** 안내에 따르면 SDK는 앱 버전과 Firebase 설치 ID를 다룬다. 설치 ID는 “a per-installation identifier (FID) that does not uniquely identify a user or physical device”다. 매니페스트에서 자동 초기화와 Analytics 수집을 꺼 두었고(`firebase_messaging_auto_init_enabled=false`, `firebase_analytics_collection_enabled=false`), 토큰은 사용자가 가족 알림을 켤 때만 요청한다. Firebase Analytics SDK는 들어 있지 않다.

**Supabase.** 서버 쪽 로그(요청 IP, 인증 이벤트, 함수 실행 시간과 상태)는 App Store 답변 문서의 근거를 그대로 따랐다. 실제 프로젝트 로그는 열어 보지 않았다(확인 필요).

### 6. 그 밖의 문항

| 문항 | 답 |
| --- | --- |
| 독립적인 보안 검토 | 받지 않았다. 선택하지 않는다. |
| Play 가족 정책 준수 배지 | 해당 없음. 어린이 대상 앱이 아니다. |
| UPI 결제 배지 | 해당 없음. |

제출 전 ‘스토어 등록정보 미리보기’에서 세 가지를 확인한다: 제3자와 공유하는 데이터가 없다고 나오는지, 전송 중 암호화가 표시되는지, 삭제 요청이 가능하다고 나오는지. 미리보기의 정확한 문구는 화면에서 본다.

### App Store 12개 유형과의 대응

| App Store 유형 | Play에서 |
| --- | --- |
| Name, Email Address, User ID | 1, 2, 3번 |
| Precise Location | 4번(판단 항목 A) |
| Coarse Location | 신고하지 않음(판단 항목 B) |
| Other User Content | 5번 |
| Customer Support | 양식 대상 아님(사용자가 메일 앱으로 보냄) |
| Product Interaction | 6번 |
| Performance Data, Other Diagnostic Data | 7번 |
| Device ID | 8번 |
| Other Data Types(보안용 IP, 알림 설정·시간대) | Play에 맞는 유형이 없다. IP는 판단 항목 B, 알림 설정은 계정에 딸린 앱 설정이다. |

## 계정 삭제 링크

**2026-12-25 반영.** 아래 표의 부족한 점은 저장소 `site/support/index.html` 원고에 반영했다. 게시된 사이트는 아직 이전 내용이다. 아래는 반영 전 상태의 기록이다.

**반영 전 상태.** `https://kang88xx.github.io/carcar-kang88/support/`에 ‘계정과 기록 삭제’ 절이 있다. 내용은 앱 안의 경로 안내와 “앱에 접근할 수 없거나 삭제 과정에서 문제가 생기면 위 이메일로 문의해 주세요” 한 문장이다. 절에 `id`가 없어 바로 가는 링크를 만들 수 없다. 게시된 페이지가 저장소 `site/`와 같다는 것은 2026-12-25에 확인했다.

**공식 요건과 비교.**

| 공식 요건 | 지금 | 부족한 것 |
| --- | --- | --- |
| 링크가 오류 없이 열린다 | 충족 | |
| 앱 이름 또는 개발자 이름이 보인다 | ‘주디’가 보인다 | |
| 삭제 요청 경로가 눈에 띄고 쉽게 찾을 수 있다. 기존 페이지를 쓰면 앵커 등으로 그 절이 두드러져야 한다 | 페이지 아래쪽 한 절 | 앵커가 없다 |
| 앱을 다시 설치하지 않고 삭제를 요청할 수 있다 | 이메일 한 문장 | 무엇을 어떻게 보내야 하는지 없다 |
| 삭제되는 데이터와 남는 데이터를 알린다 | 개인정보 처리 안내에 있다 | 이 절에는 없다 |

이대로 제출하면 데이터 삭제 문항에서 문제가 될 수 있다. 공식 문서에는 그 문항에 문제가 있으면 새 제출과 업데이트가 거절된다고 적혀 있다.

**가장 작은 수정(`site/support/index.html`). 2026-12-25에 저장소 원고에 반영했고 처리 기간 문장만 넣지 않았다. 게시는 아직이다.**

1. ‘계정과 기록 삭제’ 제목에 `id="delete-account"`를 단다.
2. 그 절의 문장을 아래 내용으로 바꾼다.
   - 첫 줄: 주디 계정과 데이터의 삭제를 요청하는 방법이라는 것.
   - 방법 1: 앱의 설정 → 개인정보와 계정 → 계정 삭제. 바로 삭제된다.
   - 방법 2(앱 없이): 가입에 쓴 Google 또는 Apple 계정의 이메일 주소에서 고객지원 이메일로 ‘주디 계정 삭제 요청’을 보낸다. 본인 확인 뒤 삭제하고 회신한다.
   - 삭제되는 것: 계정 정보(이메일, 이름, 식별자), 소유한 차량과 그 차량의 주차 이력, 가족 구성 정보, 기기 설정과 알림 토큰.
   - 남는 것: 다른 사람이 소유한 차량에 남긴 주차 기록은 작성자 표시를 지운 채 남는다. 서버 운영 로그는 서비스 제공자의 보관 정책을 따른다.
   - 처리에 걸리는 기간 한 줄. 소유자가 지킬 수 있는 기간으로 정한다.
3. `main`에 반영해 GitHub Pages에 게시한 뒤 `…/support/#delete-account`가 열리는지 확인한다. 그다음에 콘솔에 넣는다.

**이메일 삭제 요청 처리 순서(실행해 본 적 없음).** 앱의 `delete_my_account`는 로그인한 본인만 부를 수 있다. 운영자가 대신 지울 때는 Supabase SQL 편집기에서 같은 순서를 한 트랜잭션으로 실행한다. 대시보드에서 사용자만 지우면 소유 차량·아파트·초대가 걸려 실패한다.

1. 요청 메일의 발신 주소가 가입 이메일과 같은지 확인한다: `select id, email from auth.users where email = '<요청 이메일>';`
2. 찾은 `id`로 아래를 실행한다.

```sql
begin;
delete from public.vehicles where owner_id = '<id>';
delete from public.apartments where owner_id = '<id>';
delete from public.vehicle_invites where created_by = '<id>';
delete from auth.users where id = '<id>';
commit;
```

3. 다시 조회해 행이 없는지 확인하고 요청자에게 회신한다. Apple로 가입한 계정의 Apple 연결 해제는 `supabase/deployment/APPLE_SIGN_IN.md`를 따른다.

이 순서는 `supabase/migrations/20261102003806_secure_parking_rpcs.sql`의 `delete_my_account` 본문을 옮긴 것이다. 운영 DB에서 실행해 확인한 적은 없으므로 첫 요청 전에 시험 계정으로 한 번 해 본다.

**확인 필요.** 이메일로 받은 삭제 요청을 운영자가 처리하는 절차는 위와 같고, 실제로 해 본 적은 없다. 앱의 삭제는 사용자 본인만 부를 수 있는 서버 함수(`delete_my_account`)로 한다. 운영자가 대신 지우려면 Supabase 대시보드에서 같은 순서(소유 차량 → 아파트 → 초대 → 계정)로 지워야 한다. 요청이 오기 전에 한 번 정리해 둔다.

## 개인정보처리방침 보완

**2026-12-25 반영.** 아래 표의 보완 가운데 제목, ML Kit 문단, HTTPS 한 줄, 계정 삭제 링크는 저장소 `site/privacy/index.html` 원고에 넣었다. 개발자 이름 한 줄은 소유자가 정해 넣는다. 게시는 아직이다.

콘솔에 넣을 주소는 `https://kang88xx.github.io/carcar-kang88/privacy/`다. 공개 URL이고 로그인이 필요 없으며 PDF가 아니다. 앱 안에는 설정 → 개인정보 처리 안내에 같은 취지의 글이 들어 있다. 공식 요건은 “콘솔의 링크와 앱 안의 링크 또는 글”이므로 이 부분은 충족한다.

사용자 데이터 정책이 개인정보처리방침에 넣으라고 한 항목과 비교하면 다음이 부족하다.

| 정책이 요구하는 것 | 지금 | 보완 |
| --- | --- | --- |
| 개발자 정보와 문의 창구 | 이메일만 있다 | Play에 표시될 개발자 이름을 한 줄 더한다. |
| 수집·이용·공유하는 데이터와 공유 대상 | 있다. Android의 ML Kit 내용이 없다. | ‘사용하는 처리 서비스’에 문단을 더한다: Android 앱은 표지판 글자를 Google ML Kit으로 기기 안에서 읽고, 사진과 읽은 글자는 전송하지 않으며, ML Kit이 기기·앱 정보와 설치별 식별자, 성능·오류 정보를 진단과 사용 통계 목적으로 Google에 보낸다. |
| 안전한 데이터 처리 절차 | 접근 권한 설명만 있다 | 서버와의 통신이 HTTPS로 암호화된다는 한 줄을 더한다. |
| 보관·삭제 정책 | 있다 | 계정 삭제 절로 가는 링크(`../support/#delete-account`)를 더한다. |
| 개인정보처리방침이라는 분명한 표시 | 제목이 ‘개인정보 처리 안내’다 | 제목이나 첫 줄에 ‘개인정보처리방침’을 넣는다. |

이 항목들이 빠졌다고 반드시 거절된다는 뜻은 아니다. 정책 문구와 맞추는 수정이고 글 몇 줄이면 된다. 앱 안의 글(`lib/features/management.dart`의 `_privacy`)에도 ML Kit 문장을 넣으려면 새 빌드가 필요하다.

고객지원 페이지의 “기기 모델과 iOS 버전”은 “기기 모델과 OS 버전”으로 고친다.

## 광고

| 문항 | 답 | 근거 |
| --- | --- | --- |
| 앱에 광고가 있나요? | **아니요** | 광고 SDK가 없다. 배너, 전면 광고, 자사 앱 홍보 화면도 없다. |
| 광고 ID를 사용하나요?(문항이 나오면) | **아니요** | 병합된 매니페스트에 `com.google.android.gms.permission.AD_ID`가 없다. |

## 콘텐츠 등급

설문의 카테고리 이름과 문항은 공식 도움말에 실려 있지 않아 기억에 기대어 적었다. 화면의 문항을 읽고 아래 사실에 맞게 답한다.

| 묻는 내용 | 주디의 사실 |
| --- | --- |
| 이메일 주소 | IARC가 등급 인증서를 보내는 주소다. `<개발자 연락처 이메일>` |
| 카테고리 | 게임·소셜·뉴스가 아닌 유틸리티 성격의 항목을 고른다. |
| 폭력, 공포, 선정성, 욕설, 약물, 도박 | 모두 없다. |
| 사용자끼리 교류하거나 콘텐츠를 주고받는가 | **있다고 답한다.** 초대한 가족끼리 이름과 주차 위치 문구·메모를 본다. 모르는 사람과의 교류나 공개 게시는 없다. 채팅도 없다. |
| 사용자의 현재 위치를 다른 사용자와 공유하는가 | 기기 위치를 읽지 않는다. 다만 사용자가 적은 주차 위치를 가족이 본다. 문항이 기기의 실시간 위치를 묻는 것이면 **아니요**다. 문항이 넓게 쓰여 있으면 그 사실대로 답한다(확인 필요). |
| 디지털 상품 구매 | 없다. 결제가 없다. |
| 제한 없는 인터넷 접속(브라우저 기능) | 없다. 로그인 때 기기의 브라우저를 여는 것뿐이다. |

교류 문항에 ‘예’라고 답해도 등급은 가장 낮은 단계가 예상된다. 결과는 요약 화면에서 확인한다.

## 타겟층 및 콘텐츠

| 문항 | 답 |
| --- | --- |
| 타겟 연령 | **18세 이상**만 고른다. 운전자와 가족이 쓰는 앱이고 어린이를 대상으로 설계하지 않았다. |
| 어린이의 관심을 끌 수 있는 요소(문항이 나오면) | 없다. 캐릭터·게임 요소가 없다. |

공식 문서는 어린이를 포함하는 연령대를 하나라도 고르면 가족 정책이 적용된다고 적고 있다. 10대 가족 구성원이 쓸 수는 있으나 그들을 대상으로 만든 앱은 아니므로 고르지 않는다.

## 그 밖의 선언

| 선언 | 답 | 근거 |
| --- | --- | --- |
| 금융 기능 | 금융 기능 없음 | 결제·송금·대출 기능이 없다. 공식 문서: 금융 기능이 없는 앱도 없다고 내야 한다. |
| 건강 앱 | 건강 기능 없음 | 공식 문서: 건강 기능이 없는 앱도 없다고 내야 한다. |
| 정부 앱, 뉴스 앱(문항이 나오면) | 아니요 | 정부 기관과 관계없고 뉴스를 싣지 않는다. |
| 권한 선언 양식 | 나오지 않는다 | SMS·통화 기록 같은 고위험 권한이 없다. |

## 앱 액세스 (로그인 세부정보)

**답: 앱의 일부 또는 전체가 로그인으로 제한된다.**

Android 첫 화면에는 ‘Google로 계속하기’와 ‘가입 없이 먼저 둘러보기’만 있다(`lib/features/auth_screen.dart`). Apple 로그인 버튼은 iPhone·iPad에서만 나온다. 이메일·비밀번호 로그인 화면은 없다. 체험 모드는 출시 빌드에서도 열리지만 서버 저장, 가족 공유, 알림, 계정 삭제는 로그인해야 쓸 수 있다.

공식 요건 중 주디에 걸리는 것:

- “If your app requires sign-in details involving other accounts (such as "sign-in with Google, Facebook", or similar), provide all account information with detailed instructions.”
- 로그인 정보는 언제나 쓸 수 있고 다시 쓸 수 있어야 한다. 2단계 인증이나 일회용 코드가 필요하면 그것을 거치지 않는 정보를 줘야 한다.
- “Your sign-in details must be provided in English.”

**소유자가 할 일.**

1. 심사 전용 Google 계정을 새로 만든다. 개인 계정을 쓰지 않는다.
2. 그 계정의 2단계 인증을 켜지 않는다.
3. Android 기기에서 그 계정으로 주디에 로그인해 차량을 하나 등록하고 주차 기록을 두세 개 남긴다. 실제 차량 번호와 실제 아파트 이름은 쓰지 않는다. 앱은 내부 테스트로 설치한다([README.md](README.md#3-내부-테스트로-실기기-확인)). 그 계정을 내부 테스트 이메일 목록에 넣어야 한다.
4. 콘솔의 **로그인 세부정보 > 새 안내 추가**에 계정 이메일과 비밀번호를 넣는다. 이 문서나 Git에는 적지 않는다.
5. ‘기타 안내’ 칸에 아래 영어 글을 넣는다.
6. 심사와 테스트가 끝날 때까지 그 계정을 삭제하지 않고 비밀번호를 바꾸지 않는다.

Google이 낯선 기기의 로그인에 추가 확인을 요구할 수 있다. 이것은 우리가 막을 수 없다. 그래서 안내문에 로그인 없이 볼 수 있는 체험 모드도 적는다.

```text
The app UI is in Korean. On Android the only sign-in method is "Sign in with Google". There is no app-specific password, no SMS code and no paid content.

Signed-in access
1. Open the app. On the first screen tap "Google로 계속하기" (Continue with Google). A browser opens.
2. Sign in with the Google test account provided above. 2-Step Verification is off for this account. The browser then returns to the app.
3. The test account already has a vehicle, so the home tab "주차 위치" opens. If a screen asks you to connect a vehicle instead, tap "새 차량 등록", enter any unused Korean-format plate (for example 123가 4567), a nickname and a display name, then tap "차량 등록하기".
4. Tap "주차 기록하기". Type a location such as "B2 C24", or tap "표지판 촬영" to photograph a sign (text is recognized on the device and the photo is not uploaded). Tap "주차 기록 저장".
5. Bottom tabs: "주차 이력" (history), "우리 가족" (invite family members by link), "설정" (settings).
6. Account deletion is in "설정" > "개인정보와 계정" > "계정 삭제". Please do not delete the test account, because it is reused for later reviews.

Without signing in
On the first screen tap "가입 없이 먼저 둘러보기". This opens a local demo with the same screens. Demo records stay on the device and are not sent to the server. Family sharing and account deletion need the signed-in flow above.

Notes
- The app does not request location or camera permissions. Photos are taken with the system camera and read on the device.
- The launcher icon can show the saved parking floor (F1-F5, B1-B6) when the user turns on "주차 층수 앱 아이콘" in "설정". It is off by default and changes only inside this app's own icon set.
```

마지막 줄은 2026-12-25에 층수 아이콘을 설정 스위치(기본 꺼짐)로 바꾼 소스에 맞춘 것이다. 같은 날 16:09에 다시 빌드한 AAB가 이 소스다.

## 확인 필요 모음

| # | 내용 |
| --- | --- |
| 1 | 판단 항목 A: 직접 적은 주차 위치를 ‘정확한 위치’로 신고할지 소유자가 정한다. |
| 2 | 계정 생성 방식·삭제 관련 문항과 콘텐츠 등급 설문의 실제 화면 문구. |
| 3 | ML Kit의 진단 전송을 끌 수 있는지. |
| 4 | 실제 Supabase 로그 내용과 보관 설정. |
| 5 | 이메일로 받은 계정 삭제 요청을 운영자가 처리하는 절차. |
| 6 | 콘텐츠 등급 설문의 위치 공유 문항이 직접 적은 주차 위치까지 포함하는지. |
| 7 | 계정 삭제 링크와 개인정보처리방침 보완이 게시됐는지(사이트 수정 뒤). |
