import Flutter
import UIKit
import CoreImage
import Vision
import WidgetKit
import ActivityKit
import UserNotifications
import AuthenticationServices
import CryptoKit
import Security
import app_links

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let groupID = "group.com.kang88.carcar"
  private var findingTask: Task<Void, Never>?
  private var lastFindingLocation: [String]?
  private var findingUpdate: Task<Void, Never>?
  private let familyPush = PushNotifications()
  private var changingLauncherIcon = false
  private var appleSignInRequest: AppleSignInRequest?
  // Keep legacy names readable so an upgrade can restore or replace an old icon.
  private let launcherIcons = [
    "car_blue": "AppIconBlue", "car_black": "AppIconBlack",
    "car_white": "AppIconWhite", "car_gold": "AppIconGold",
    "car_mint": "AppIconMint", "car_purple": "AppIconPurple",
    "car_red": "AppIconRed", "car_gray": "AppIconGray",
    "floor_f1": "AppIconFloorF1", "floor_f2": "AppIconFloorF2",
    "floor_f3": "AppIconFloorF3", "floor_f4": "AppIconFloorF4",
    "floor_f5": "AppIconFloorF5",
    "floor_b1": "AppIconFloorB1", "floor_b2": "AppIconFloorB2",
    "floor_b3": "AppIconFloorB3", "floor_b4": "AppIconFloorB4",
    "floor_b5": "AppIconFloorB5", "floor_b6": "AppIconFloorB6"
  ]

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    // The timer that ends a finding display dies with the app. Remove displays
    // whose time already ran out; one that is still running is kept.
    if #available(iOS 16.2, *) {
      Task { @MainActor in
        for activity in Activity<ParkingAttributes>.activities where activity.content.state.expiresAt <= Date() {
          await activity.end(nil, dismissalPolicy: .immediate)
        }
      }
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(name: "carcar/native", binaryMessenger: engineBridge.applicationRegistrar.messenger())
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return }
      let args = call.arguments as? [String: Any] ?? [:]
      switch call.method {
      case "signInWithApple": self.signInWithApple(result: result)
      case "pushStatus": self.familyPush.status(result: result)
      case "registerPush": self.familyPush.register(requestPermission: args["requestPermission"] as? Bool ?? true, result: result)
      case "disablePush": self.familyPush.disable(result: result)
      case "shareText": self.shareText(args, result: result)
      case "launcherIconState": result(self.launcherIconState())
      case "setLauncherIcon": self.setLauncherIcon(args, result: result)
      case "recognizeText": self.recognizeText(args, result: result)
      case "updateWidgetSession", "clearWidgetSession":
        do {
          if call.method == "updateWidgetSession" { try WidgetSession.update(args) }
          else { try WidgetSession.clear() }
          if #available(iOS 14.0, *) { WidgetCenter.shared.reloadAllTimelines() }
          result(nil)
        } catch { result(FlutterError(code: "widget_session_failed", message: "위젯 보안 설정을 갱신하지 못했어요.", details: nil)) }
      case "updateSnapshot":
        self.updateSnapshot(args, result: result)
      case "clearSnapshot":
        do { try WidgetSession.clear() }
        catch { result(FlutterError(code: "widget_clear_failed", message: "위젯 로그인을 지우지 못했어요. 다시 시도해 주세요.", details: nil)); return }
        UserDefaults(suiteName: self.groupID)?.removeObject(forKey: "parkingSnapshot")
        if #available(iOS 14.0, *) { WidgetCenter.shared.reloadAllTimelines() }
        self.stopFinding(result: result)
      case "startFinding": self.startFinding(args, result: result)
      case "stopFinding": self.stopFinding(result: result)
      default: result(FlutterMethodNotImplemented)
      }
    }
  }

  private var activeWindow: UIWindow? {
    UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .filter { $0.activationState == .foregroundActive }
      .flatMap { $0.windows }
      .first { $0.isKeyWindow && !$0.isHidden }
  }

  override func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
    familyPush.registered(token: deviceToken)
    super.application(application, didRegisterForRemoteNotificationsWithDeviceToken: deviceToken)
  }

  override func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
    familyPush.registrationFailed()
    super.application(application, didFailToRegisterForRemoteNotificationsWithError: error)
  }

  override func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
    if familyPush.isFamily(notification.request.content) {
      guard familyPush.enabled else { completionHandler([]); return }
      if #available(iOS 14.0, *) { completionHandler([.banner, .list, .sound]) }
      else { completionHandler([.alert, .sound]) }
    } else {
      super.userNotificationCenter(center, willPresent: notification, withCompletionHandler: completionHandler)
    }
  }

  private func shareText(_ args: [String: Any], result: @escaping FlutterResult) {
    guard let text = args["text"] as? String,
          !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
          text.utf16.count <= 4096 else {
      result(FlutterError(code: "invalid_share_text", message: "공유할 내용을 확인해 주세요.", details: nil)); return
    }
    guard UIApplication.shared.applicationState == .active,
          let presenter = activeWindow?.rootViewController,
          presenter.presentedViewController == nil,
          presenter.viewIfLoaded?.window != nil else { result(false); return }
    let sheet = UIActivityViewController(activityItems: [text], applicationActivities: nil)
    if let popover = sheet.popoverPresentationController {
      popover.sourceView = presenter.view
      popover.sourceRect = CGRect(x: presenter.view.bounds.midX, y: presenter.view.bounds.midY, width: 1, height: 1)
      popover.permittedArrowDirections = []
    }
    // Presentation success does not mean the user sent an invitation.
    presenter.present(sheet, animated: true) { result(true) }
  }

  private func signInWithApple(result: @escaping FlutterResult) {
    guard appleSignInRequest == nil else {
      result(FlutterError(code: "apple_sign_in_busy", message: "진행 중인 Apple 로그인을 먼저 완료해 주세요.", details: nil)); return
    }
    guard UIApplication.shared.applicationState == .active,
          let anchor = activeWindow, !anchor.isHidden,
          anchor.rootViewController?.viewIfLoaded?.window != nil else {
      result(FlutterError(code: "apple_sign_in_unavailable", message: "앱으로 돌아온 뒤 Apple 로그인을 다시 시도해 주세요.", details: nil)); return
    }
    let request = AppleSignInRequest(anchor: anchor) { [weak self] value in
      self?.appleSignInRequest = nil
      result(value)
    }
    appleSignInRequest = request
    request.start()
  }

  private func launcherIconState() -> [String: Any] {
    let app = UIApplication.shared
    let iconId = launcherIcons.first { $0.value == app.alternateIconName }?.key
    return ["supported": app.supportsAlternateIcons, "iconId": iconId as Any? ?? NSNull()]
  }

  private func setLauncherIcon(_ args: [String: Any], result: @escaping FlutterResult) {
    let app = UIApplication.shared
    guard app.supportsAlternateIcons else {
      result(FlutterError(code: "unsupported", message: "이 기기에서는 앱 아이콘을 바꿀 수 없어요.", details: nil)); return
    }
    guard args.keys.contains("iconId") else {
      result(FlutterError(code: "invalid_icon", message: "변경할 아이콘을 선택해 주세요.", details: nil)); return
    }
    let value = args["iconId"]
    var name: String?
    if let value, !(value is NSNull) {
      guard let iconId = value as? String, iconId.hasPrefix("floor_"), let asset = launcherIcons[iconId] else {
        result(FlutterError(code: "invalid_icon", message: "지원하는 아이콘을 선택해 주세요.", details: nil)); return
      }
      name = asset
    }
    guard !changingLauncherIcon, app.applicationState == .active else {
      result(FlutterError(code: "icon_change_busy", message: "앱으로 돌아온 뒤 다시 시도해 주세요.", details: nil)); return
    }
    if app.alternateIconName == name { result(launcherIconState()); return }
    changingLauncherIcon = true
    app.setAlternateIconName(name) { [weak self] error in
      DispatchQueue.main.async {
        guard let self else { return }
        self.changingLauncherIcon = false
        if error != nil {
          result(FlutterError(code: "icon_change_failed", message: "아이콘을 바꾸지 못했어요. 잠시 후 다시 시도해 주세요.", details: nil))
        } else {
          result(self.launcherIconState())
        }
      }
    }
  }

  private func recognizeText(_ args: [String: Any], result: @escaping FlutterResult) {
    guard let path = args["path"] as? String, FileManager.default.fileExists(atPath: path) else {
      result(FlutterError(code: "image_missing", message: "사진을 다시 선택해 주세요.", details: nil)); return
    }
    DispatchQueue.global(qos: .userInitiated).async {
      do {
        let lines = try Self.parkingText(at: URL(fileURLWithPath: path))
        DispatchQueue.main.async { result(lines) }
      } catch {
        DispatchQueue.main.async {
          result(FlutterError(code: "ocr_failed", message: "글자를 읽지 못했어요. 직접 입력해 주세요.", details: nil))
        }
      }
    }
  }

  /// Each line with its place in the upright photo, as fractions measured
  /// from the top-left corner, so the app can tell the sign from small print.
  private static func parkingText(at url: URL) throws -> [[String: Any]] {
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.usesLanguageCorrection = false
    let supported = try request.supportedRecognitionLanguages()
    request.recognitionLanguages = ["ko-KR", "en-US"].filter { supported.contains($0) }
    let image = CIImage(contentsOf: url, options: [.applyOrientationProperty: true])
    let size = image?.extent.size ?? CGSize(width: 1, height: 1)
    func side(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
      hypot((a.x - b.x) * size.width, (a.y - b.y) * size.height)
    }
    func read(_ handler: VNImageRequestHandler) throws -> [(text: String, box: CGRect)] {
      try handler.perform([request])
      return (request.results ?? []).compactMap { line in
        guard let text = line.topCandidates(1).first?.string,
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        // Side lengths, not the upright box: tilt makes long small print look tall.
        let width = (side(line.topLeft, line.topRight) + side(line.bottomLeft, line.bottomRight)) / 2 / size.width
        let height = (side(line.topLeft, line.bottomLeft) + side(line.topRight, line.bottomRight)) / 2 / size.height
        // Vision measures from the bottom-left corner.
        let box = line.boundingBox
        return (text, CGRect(x: box.midX - width / 2, y: 1 - box.midY - height / 2, width: width, height: height))
      }
    }
    var lines = try read(VNImageRequestHandler(url: url, options: [:]))
    // A plate, a phone number or "출구" alone is not a location, so the
    // pillar may still be unread.
    let plate = "[0-9]{2,3} ?[가-힣] ?[0-9]{4}"
    let code = "(?<![A-Za-z])[A-Za-z]{1,2} ?-?[0-9]+(?![0-9.])|[가나다라마바사아] ?-?[0-9]|지하 ?[0-9]|[0-9] ?(층|호|동|번|열)"
    func located(_ text: String) -> Bool {
      text.replacingOccurrences(of: plate, with: " ", options: .regularExpression)
        .range(of: code, options: .regularExpression) != nil
    }
    if !lines.contains(where: { located($0.text) }), let image, size.width * size.height <= 12_000_000 {
      // Vision sometimes misses white Korean lettering on a dark pillar.
      let inverted = image.applyingFilter("CIColorInvert")
      let extra = (try? read(VNImageRequestHandler(ciImage: inverted, options: [:]))) ?? []
      let first = lines
      for new in extra {
        if located(new.text) {
          // The first reading of the same spot was not a location, so this one replaces it.
          lines.removeAll { new.box.contains(CGPoint(x: $0.box.midX, y: $0.box.midY)) }
          lines.append(new)
        } else if !first.contains(where: { $0.box.intersects(new.box) }) {
          lines.append(new)
        }
      }
    }
    return lines.map { line in
      [
        "text": line.text,
        "left": Double(line.box.minX), "top": Double(line.box.minY),
        "width": Double(line.box.width), "height": Double(line.box.height),
      ]
    }
  }

  func updateSnapshot(_ args: [String: Any], result: @escaping FlutterResult) {
    var snapshot: [String: Any] = [:]
    for key in ["vehicleName", "floor", "zone", "spot", "locationLabel", "updatedAt", "userId", "vehicleId"] {
      snapshot[key] = String((args[key] as? String ?? "").prefix(100))
    }
    snapshot["isDemo"] = args["isDemo"] as? Bool ?? false
    do { try WidgetSession.locked { try WidgetSnapshots.merge(snapshot) } }
    catch { result(FlutterError(code: "app_group_unavailable", message: "위젯 공유 설정을 확인해 주세요.", details: nil)); return }
    if #available(iOS 14.0, *) { WidgetCenter.shared.reloadAllTimelines() }
    if #available(iOS 17.0, *) {
      let previous = findingUpdate
      findingUpdate = Task { @MainActor in
        await previous?.value
        await refreshActiveFinding()
        result(nil)
      }
    } else {
      result(nil)
    }
  }

  @available(iOS 17.0, *)
  @MainActor private func refreshActiveFinding() async {
    guard let snapshot = UserDefaults(suiteName: groupID)?.dictionary(forKey: "parkingSnapshot"),
          let user = snapshot["userId"] as? String, !user.isEmpty,
          let vehicle = snapshot["vehicleId"] as? String, !vehicle.isEmpty,
          let demo = snapshot["isDemo"] as? Bool,
          WidgetSnapshots.timestampMicros(snapshot["updatedAt"]) != nil else { return }
    for activity in Activity<ParkingAttributes>.activities {
      let old = activity.content.state
      guard activity.attributes.userId == user, activity.attributes.vehicleId == vehicle,
            activity.attributes.isDemo == demo, old.expiresAt > Date() else { continue }
      // ActivityKit can publish content back to this process after update returns.
      // Deduplicate against submitted records, not that lagging content.
      let location = [activity.id] + ["locationLabel", "floor", "zone", "spot"].map { snapshot[$0] as? String ?? "" }
      if lastFindingLocation == location { continue }
      await activity.update(ActivityContent(state: findingState(snapshot, expiresAt: old.expiresAt), staleDate: old.expiresAt))
      lastFindingLocation = location
    }
  }

  @available(iOS 17.0, *)
  private func findingState(_ args: [String: Any], expiresAt: Date) -> ParkingAttributes.ContentState {
    let label = String((args["locationLabel"] as? String ?? "").prefix(80))
    return ParkingAttributes.ContentState(
      locationLabel: label.isEmpty ? nil : label,
      floor: String((args["floor"] as? String ?? "").prefix(20)),
      zone: String((args["zone"] as? String ?? "").prefix(20)),
      spot: String((args["spot"] as? String ?? "").prefix(20)), expiresAt: expiresAt)
  }

  func startFinding(_ args: [String: Any], result: @escaping FlutterResult) {
    guard let minutes = args["minutes"] as? Int, [60, 120, 240, 480].contains(minutes) else {
      result(FlutterError(code: "invalid_duration", message: "1·2·4·8시간 중 선택해 주세요.", details: nil)); return
    }
    guard #available(iOS 17.0, *), ActivityAuthorizationInfo().areActivitiesEnabled else {
      result(false); return
    }
    findingTask?.cancel()
    findingTask = Task { @MainActor in
      for activity in Activity<ParkingAttributes>.activities { await activity.end(nil, dismissalPolicy: .immediate) }
      if Task.isCancelled { result(false); return }
      let end = Date().addingTimeInterval(TimeInterval(minutes * 60))
      // A save can finish while ending the previous activity.
      let accepted = UserDefaults(suiteName: self.groupID)?.dictionary(forKey: "parkingSnapshot")
      let sameScope = ["userId", "vehicleId"].allSatisfy {
        guard let id = args[$0] as? String, !id.isEmpty else { return false }
        return accepted?[$0] as? String == id
      } && accepted?["isDemo"] as? Bool == args["isDemo"] as? Bool
      let current: [String: Any]
      if let accepted, sameScope, let saved = WidgetSnapshots.timestampMicros(accepted["updatedAt"]),
         saved >= (WidgetSnapshots.timestampMicros(args["updatedAt"]) ?? .min) {
        current = accepted
      } else {
        current = args
      }
      let state = self.findingState(current, expiresAt: end)
      do {
        let activity = try Activity.request(
          attributes: ParkingAttributes(vehicleName: String((args["vehicleName"] as? String ?? "우리 차").prefix(40)),
                                        userId: args["userId"] as? String, vehicleId: args["vehicleId"] as? String,
                                        isDemo: args["isDemo"] as? Bool),
          content: ActivityContent(state: state, staleDate: end), pushType: nil)
        result(true)
        do { try await Task.sleep(nanoseconds: UInt64(minutes) * 60 * 1_000_000_000) }
        catch { return }
        await activity.end(nil, dismissalPolicy: .immediate)
      } catch {
        result(FlutterError(code: "live_activity_failed", message: "차량 찾기 표시를 시작하지 못했어요.", details: nil))
      }
    }
  }

  func stopFinding(result: @escaping FlutterResult) {
    findingTask?.cancel()
    findingTask = nil
    if #available(iOS 16.2, *) {
      Task { @MainActor in
        for activity in Activity<ParkingAttributes>.activities { await activity.end(nil, dismissalPolicy: .immediate) }
        result(nil)
      }
    } else { result(nil) }
  }
}

/// Holds one system authentication request and its secrets only until completion.
private final class AppleSignInRequest: NSObject, ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding {
  private let anchor: UIWindow
  private var completion: FlutterResult?
  private var controller: ASAuthorizationController?
  private var rawNonce: String?
  private var state: String?

  init(anchor: UIWindow, completion: @escaping FlutterResult) {
    self.anchor = anchor
    self.completion = completion
  }

  private static func randomValue() -> String? {
    var bytes = [UInt8](repeating: 0, count: 32)
    let status = bytes.withUnsafeMutableBytes { buffer in
      SecRandomCopyBytes(kSecRandomDefault, buffer.count, buffer.baseAddress!)
    }
    guard status == errSecSuccess else { return nil }
    return bytes.map { String(format: "%02x", $0) }.joined()
  }

  func start() {
    guard let nonce = Self.randomValue(), let requestState = Self.randomValue() else {
      finish(FlutterError(code: "apple_sign_in_unavailable", message: "Apple 로그인을 준비하지 못했어요. 다시 시도해 주세요.", details: nil)); return
    }
    rawNonce = nonce
    state = requestState
    let request = ASAuthorizationAppleIDProvider().createRequest()
    request.requestedScopes = [.fullName, .email]
    request.nonce = SHA256.hash(data: Data(nonce.utf8)).map { String(format: "%02x", $0) }.joined()
    request.state = requestState
    let controller = ASAuthorizationController(authorizationRequests: [request])
    self.controller = controller
    controller.delegate = self
    controller.presentationContextProvider = self
    controller.performRequests()
  }

  func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
    anchor
  }

  func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
    guard controller === self.controller else { return }
    guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
          credential.state == state, let nonce = rawNonce,
          let tokenData = credential.identityToken,
          let token = String(data: tokenData, encoding: .utf8), !token.isEmpty,
          let codeData = credential.authorizationCode,
          let code = String(data: codeData, encoding: .utf8), !code.isEmpty,
          !credential.user.isEmpty else {
      finish(FlutterError(code: "apple_credential_invalid", message: "Apple 로그인 결과를 확인하지 못했어요. 다시 시도해 주세요.", details: nil)); return
    }
    let fullName = credential.fullName.map { PersonNameComponentsFormatter().string(from: $0) }
    finish([
      "identityToken": token,
      "authorizationCode": code,
      "userIdentifier": credential.user,
      "rawNonce": nonce,
      "fullName": fullName as Any? ?? NSNull()
    ])
  }

  func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
    guard controller === self.controller else { return }
    if let error = error as? ASAuthorizationError, error.code == .canceled {
      finish(nil)
    } else {
      finish(FlutterError(code: "apple_sign_in_failed", message: "Apple 로그인을 완료하지 못했어요. 다시 시도해 주세요.", details: nil))
    }
  }

  private func finish(_ value: Any?) {
    let callback = completion
    completion = nil
    controller = nil
    rawNonce = nil
    state = nil
    callback?(value)
  }
}

// app_links 6.4.1 receives warm URLs through Flutter's legacy plugin fallback,
// but does not implement didFinishLaunchingWithOptions for cold scene links.
// Forward only those initial links here; super handles all warm scene events.
class SceneDelegate: FlutterSceneDelegate {
  override func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    var delivered = Set<URL>()
    for context in connectionOptions.urlContexts {
      if delivered.insert(context.url).inserted { AppLinks.shared.handleLink(url: context.url) }
    }
    for activity in connectionOptions.userActivities {
      if let url = activity.webpageURL, delivered.insert(url).inserted {
        AppLinks.shared.handleLink(url: url)
      }
    }
  }
}
