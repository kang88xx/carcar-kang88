import ActivityKit
import Flutter
import UIKit
import XCTest
@testable import Runner

class RunnerTests: XCTestCase {
  @MainActor func testActiveFindingFollowsOnlyItsConfirmedLocation() async throws {
    guard #available(iOS 17.0, *) else { throw XCTSkip("Requires Live Activities") }
    #if !targetEnvironment(simulator)
    throw XCTSkip("Run on an isolated simulator")
    #endif
    let defaults = try XCTUnwrap(UserDefaults(suiteName: WidgetSession.group))
    let original = defaults.dictionary(forKey: "parkingSnapshot")
    guard Activity<ParkingAttributes>.activities.isEmpty, original == nil || original?["isDemo"] as? Bool == true else {
      throw XCTSkip("Requires an unused simulator or demo fixture")
    }
    defer { defaults.set(original, forKey: "parkingSnapshot") }
    addTeardownBlock {
      for activity in Activity<ParkingAttributes>.activities {
        await activity.end(nil, dismissalPolicy: .immediate)
      }
    }
    let app = try XCTUnwrap(UIApplication.shared.delegate as? AppDelegate)
    var snapshot: [String: Any] = ["userId": "test-user", "vehicleId": "test-car", "isDemo": true,
      "vehicleName": "QA", "locationLabel": "103동 P-27", "updatedAt": "2026-12-07T10:00:00Z", "minutes": 60]
    func sync() async {
      let result: Any? = await withCheckedContinuation { continuation in
        app.updateSnapshot(snapshot) { continuation.resume(returning: $0) }
      }
      XCTAssertNil(result)
    }
    await sync()
    XCTAssertTrue(Activity<ParkingAttributes>.activities.isEmpty)
    var startRequest = snapshot
    startRequest["locationLabel"] = "이전 주차 위치"
    startRequest["updatedAt"] = "2026-12-07T09:59:59.999999Z"
    let started: Any? = await withCheckedContinuation { continuation in
      app.startFinding(startRequest) { continuation.resume(returning: $0) }
    }
    XCTAssertEqual(started as? Bool, true)
    let activity = try XCTUnwrap(Activity<ParkingAttributes>.activities.first)
    let deadline = activity.content.state.expiresAt
    XCTAssertEqual(activity.content.state.locationLabel, "103동 P-27")
    snapshot["locationLabel"] = "정문 옆 A-007"
    snapshot["updatedAt"] = "2026-12-07T10:01:00Z"
    await sync()
    // The system reports content updates asynchronously, including after
    // activity.update() completes.
    for _ in 0..<100 {
      if Activity<ParkingAttributes>.activities.first?.content.state.locationLabel == "정문 옆 A-007" { break }
      try await Task.sleep(nanoseconds: 50_000_000)
    }
    let current = try XCTUnwrap(Activity<ParkingAttributes>.activities.first)
    XCTAssertEqual(current.id, activity.id)
    XCTAssertEqual(current.content.state.locationLabel, "정문 옆 A-007")
    XCTAssertEqual(current.content.state.expiresAt, deadline)
    snapshot["locationLabel"] = "지연된 이전 위치"
    snapshot["updatedAt"] = "2026-12-07T10:00:59.999999Z"
    await sync()
    XCTAssertEqual(Activity<ParkingAttributes>.activities.first?.content.state.locationLabel, "정문 옆 A-007")
    snapshot["userId"] = "different-user"
    snapshot["locationLabel"] = "다른 사용자"
    await sync()
    XCTAssertEqual(Activity<ParkingAttributes>.activities.first?.content.state.locationLabel, "정문 옆 A-007")
    let _: Any? = await withCheckedContinuation { continuation in
      app.stopFinding { continuation.resume(returning: $0) }
    }
    XCTAssertTrue(Activity<ParkingAttributes>.activities.isEmpty)
  }
}
