# iOS 표지판 인식 — 맥에서 적용·확인할 것 (2026-12-24)

**2026-12-27 맥에서 적용했습니다.** 아래 "제안 패치"는 당시 초안이고, 실제 코드는 `ios/Runner/AppDelegate.swift`의 `parkingText(at:)`입니다. 초안과 다른 점과 확인한 범위는 다음과 같습니다.

| 항목 | 결과 |
| --- | --- |
| 기울어진 사진의 줄 높이 | 적용. Vision이 기울어진 꼭짓점을 돌려주는 것을 확인했습니다. 10° 기운 장면에서 긴 안내문 줄의 높이가 0.106 → 0.022(똑바로 찍었을 때 0.016)로 줄었습니다. |
| 색 반전 재시도 | 적용. 위치 코드처럼 보이는 줄이 하나도 없을 때 다시 읽습니다. 번호판(렌터카 `12호 3456` 포함)·전화번호·`CCTV 24`·`H 2.3m`는 위치로 치지 않습니다. 반전 쪽에서 위치 코드가 읽히면 같은 자리의 첫 판독을 대체합니다. |
| `minimumTextHeight = 0.01` | **넣지 않았습니다.** 실행 시 기본값은 0.0이고, 기본값·0.01·0.003의 판독 결과가 같았습니다(0.03125로 올리면 나빠짐). 글자 높이가 사진의 0.5%인 줄까지 기본값으로 읽혔습니다. |
| 인식 시간 | 재시도가 도는 장면에서 약 2배(맥 기준 0.10초 → 0.18초). 그 밖의 장면은 차이 없음. |

확인 방법: 실제 함수 본문을 그대로 떼어 맥의 Vision(macOS 27.3)으로 그린 장면 27개를 적용 전후 비교했고, 읽힌 글자는 모든 장면에서 같았습니다. iOS 27.2 시뮬레이터의 `scripts/ios_qa.sh`(앱 안에서 실제 Vision 호출 포함)도 통과했습니다.

재시도 여부를 가르는 판별식의 알려진 빈틈(결과가 틀리는 것이 아니라 재시도를 한 번 덜 하거나 더 하는 정도): `2번 출구`, `B1~B3`, 하이픈이 든 번호판 `12가-3456`, `GS25` 같은 글자는 위치로 보아 재시도를 건너뛰고, `3F`, `차-7`, `기둥 37`은 위치로 보지 않아 한 번 더 읽습니다. 실제 사진에서 문제가 되는 사례가 모이면 그때 고칩니다.

**확인하지 못한 것:** 실제 카메라 사진. 그린 장면에서는 Vision이 흰 글씨·옅은 글씨를 첫 판독에서 모두 읽어, 반전 재시도가 줄을 더하거나 대체하는 경로는 실제 사진으로 재현하지 못했습니다. 아래 "실기기 확인 순서"는 그대로 남아 있습니다(3번의 `minimumTextHeight` 비교는 기본값이 이미 0이라 우선순위가 낮습니다).

## 왜 필요한가

촬영 → 글자 인식 단계(`ios/Runner/AppDelegate.swift`의 `parkingText`)를 검토한 결과입니다.

1. **색 반전 재시도가 거의 돌지 않습니다.** 어두운 기둥의 흰 글씨를 Vision이 놓치는 경우를 위해 반전 이미지로 다시 읽는 단계가 있는데, 지금은 "한 줄도 못 읽었을 때"만 실행됩니다. 번호판이나 "출구" 한 줄만 읽혀도 재시도가 안 되어 기둥 번호를 놓칩니다.
2. **`minimumTextHeight`가 기본값입니다.** Apple 문서상 기본은 이미지 높이의 1/32(2200×2933 세로 사진에서 약 92px)라, 멀리서 찍은 표지판이 걸러질 수 있습니다. 실제 동작이 문서보다 너그러운지는 기기에서 확인이 필요합니다.
3. **기울어진 사진에서 줄 높이가 부풀려집니다.** 수평 사각형(`boundingBox`)만 넘기기 때문에 긴 작은 글씨가 크게 계산됩니다. 이 문제는 Dart 쪽(`readSign`의 글자 폭 기준 높이 상한)에서 이미 보정했고 Android는 네이티브도 고쳤습니다. iOS 네이티브 쪽은 아래 패치로 더 정확해질 수 있지만, Vision이 기울어진 글자에 대해 기울어진 꼭짓점을 실제로 돌려주는지는 기기에서 확인해야 합니다.

## 제안 패치 (미검증)

`parkingText(at:)` 전체를 아래로 바꿉니다. 반환 형식(text/left/top/width/height, 0–1, 왼쪽 위 원점)은 그대로입니다.

```swift
  private static func parkingText(at url: URL) throws -> [[String: Any]] {
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.usesLanguageCorrection = false
    request.minimumTextHeight = 0.01
    let supported = try request.supportedRecognitionLanguages()
    request.recognitionLanguages = ["ko-KR", "en-US"].filter { supported.contains($0) }
    let image = CIImage(contentsOf: url, options: [.applyOrientationProperty: true])
    let size = image?.extent.size ?? CGSize(width: 1, height: 1)
    func side(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
      hypot((a.x - b.x) * size.width, (a.y - b.y) * size.height)
    }
    func read(_ handler: VNImageRequestHandler) throws -> [(text: String, box: CGRect)] {
      try handler.perform([request])
      var lines: [(text: String, box: CGRect)] = []
      for line in request.results ?? [] {
        guard let text = line.topCandidates(1).first?.string,
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { continue }
        // Side lengths, not the upright box: tilt makes long small print look tall.
        let w = (side(line.topLeft, line.topRight) + side(line.bottomLeft, line.bottomRight)) / 2 / size.width
        let h = (side(line.topLeft, line.bottomLeft) + side(line.topRight, line.bottomRight)) / 2 / size.height
        let box = line.boundingBox
        // Vision measures from the bottom-left corner.
        lines.append((text: text, box: CGRect(x: box.midX - w / 2, y: 1 - box.midY - h / 2, width: w, height: h)))
      }
      return lines
    }
    var lines = try read(VNImageRequestHandler(url: url, options: [:]))
    let code = "[A-Za-z] ?-?[0-9]|지하 ?[0-9]|[0-9] ?(층|호|동|번|열)"
    let found = lines.contains { $0.text.range(of: code, options: .regularExpression) != nil }
    if !found, let image = image, size.width * size.height <= 12_000_000 {
      // Vision sometimes misses white Korean lettering on a dark pillar.
      let inverted = image.applyingFilter("CIColorInvert")
      let extra = (try? read(VNImageRequestHandler(ciImage: inverted, options: [:]))) ?? []
      let first = lines
      lines += extra.filter { new in !first.contains { $0.box.intersects(new.box) } }
    }
    return lines.map { line in
      ["text": line.text,
       "left": Double(line.box.minX), "top": Double(line.box.minY),
       "width": Double(line.box.width), "height": Double(line.box.height)]
    }
  }
```

주의: 위치 코드가 없는 사진에서는 인식을 두 번 하므로 시간이 약 두 배가 됩니다. `minimumTextHeight`를 낮추면 시간과 메모리가 더 듭니다.

## 실기기 확인 순서

1. 같은 표지판을 **똑바로 / 10° 기울여 / 가로 양방향**으로 찍고, 네이티브가 돌려준 줄과 상자를 로그로 남겨 비교합니다.
2. **어두운 기둥의 흰 글씨** + 화면 안에 번호판이 같이 있는 장면: 패치 전후로 기둥 번호가 읽히는지.
3. **멀리서 찍은 작은 표지판**: `minimumTextHeight` 0.01과 기본값 비교, 인식 시간.
4. 휴대폰을 위나 아래로 향해 찍었을 때 방향(EXIF)이 맞는지.

## 그 밖에 확인된 것

- iOS 15에서는 Vision이 한국어를 지원하지 않아 영어로만 읽습니다(한국어는 iOS 16부터). 지원 최소 버전이 15라면 안내가 필요합니다.
- 30초 시간 초과 후에도 네이티브 인식은 취소되지 않아, 두 번째 촬영과 겹칠 수 있습니다.
- 가로 사진은 2200×1650으로 줄어듭니다. 양변 상한을 3000으로 두면 가로 사진의 작은 글씨에 유리합니다.
- Vision 후보를 3개까지 받아 코드 모양인 후보를 우선하는 방법은 효과가 클 수 있으나, 실제 오인식 사례를 먼저 모은 뒤 적용하는 것이 안전합니다.
