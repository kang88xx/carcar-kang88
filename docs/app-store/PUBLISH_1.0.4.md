# 주디 1.0.4 (19) App Store 심사 제출

2026년 12월 7일 19:47 KST, Apple은 버전 및 제출 상태를 모두 `WAITING_FOR_REVIEW`로 반환했다. 출시 방식은 `AFTER_APPROVAL`이다. 제출 당시 대한민국 스토어에는 1.0.3이 공개되어 있었다. [심사 접수 확인](https://github.com/kang88xx/60base-mobile-build/actions/runs/47803599651)

| 항목 | 확인값 |
| --- | --- |
| 앱 | 주디 (주차 어디?) - 주차 위치 기록 |
| 부제 | 표지판 촬영과 위젯으로 가족 차 찾기 |
| App Store 앱 ID | 6829616379 |
| 제출 ID | c9362b44-d73e-4e4b-9ec4-78be50ae7c75 |
| 버전 ID | 0cc2bab5-7143-45ea-b83f-9d0a29fee33a |
| 빌드 ID | d7d77d3e-d6fa-4cb4-beea-0678d8dd3a1d |
| 제품 및 비공개 서명 소스 | `c0d76b3` · `806a0c4` |
| Apple 처리 상태 | `VALID`, 빌드 19 연결 확인 |
| 이미지 | iPhone 1320×2868, iPad 2064×2752 각각 5장 |

Apple에서 한국어 이름·부제·설명·검색어·새 기능 문구·심사 안내를 다시 읽어 원고와 대조했다. 스크린샷 10장의 전달 상태·순서·체크섬도 확인했다. [한국어 등록 원고](update-1.0.4.json) · [자료와 빌드 연결 확인](https://github.com/kang88xx/60base-mobile-build/actions/runs/47803410233) · [서명과 업로드](https://github.com/kang88xx/60base-mobile-build/actions/runs/47801612569)

Flutter 테스트는 392개 통과·4개 건너뜀, 정적 분석 문제 0개였다. 시뮬레이터에서 실제 층수 아이콘 전환과 ActivityKit의 최신 위치 갱신을 검증했다. iOS 27.2 Vision은 생성한 표지판 30장 중 28장을 정확히 읽었고, 한글 표지 2장은 빈 결과로 직접 입력이 가능했다. 기둥 번호나 모호한 층 표기를 기본 P 아이콘으로 표시하고, 어두운 사진에서 판독 결과가 비면 한 번 명암을 반전해 재시도하도록 수정했다. 실물 카메라와 가족 두 실기기 사이의 알림 도달 시간은 측정하지 않았다.

운영 DB에 `freeform_parking_location`을 적용했다. 운영 이력 버전은 `20261207102049`이며 배포한 함수와 검사본의 일치, 기록 접근 정책, 기존 저장 호출의 호환을 확인했다. 주디 알림 제목과 한국어 지원 사이트도 배포했다. [고객지원](https://kang88xx.github.io/carcar-kang88/support/)
