import AppKit
#if canImport(Sparkle) && arch(arm64)
import Sparkle
#endif

// The standalone film renderer builds the drawing sources without SwiftPM.
final class AppUpdates: NSObject {
  weak var status: StatusBarController?
  fileprivate var pending: String? {
    didSet { status?.showUpdate(pending) }
  }
  #if canImport(Sparkle) && arch(arm64)
  private lazy var controller = SPUStandardUpdaterController(
    startingUpdater: false, updaterDelegate: nil, userDriverDelegate: self)

  func start() {
    guard Bundle.main.bundleIdentifier == "com.ximo.deepdrop" else { return }
    controller.startUpdater()
  }

  var automatic: Bool {
    get { controller.updater.automaticallyChecksForUpdates }
    set {
      controller.updater.automaticallyChecksForUpdates = newValue
      controller.updater.automaticallyDownloadsUpdates = newValue
    }
  }
  var canCheck: Bool { controller.updater.canCheckForUpdates }
  func check() { controller.checkForUpdates(nil) }
  #else
  func start() {}
  var automatic = false
  var canCheck: Bool { false }
  func check() {}
  #endif
}

#if canImport(Sparkle) && arch(arm64)
extension AppUpdates: SPUStandardUserDriverDelegate {
  var supportsGentleScheduledUpdateReminders: Bool { true }

  func standardUserDriverShouldHandleShowingScheduledUpdate(
    _ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool
  ) -> Bool {
    // Respect hidden menu icons. Critical fixes keep Sparkle's normal alerts.
    update.isCriticalUpdate || status?.hasVisibleIcon != true
  }

  func standardUserDriverWillHandleShowingUpdate(
    _ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState
  ) {
    if !handleShowingUpdate { pending = update.displayVersionString }
  }

  func standardUserDriverWillFinishUpdateSession() { pending = nil }
  func standardUserDriverDidReceiveUserAttention(forUpdate update: SUAppcastItem) { pending = nil }
}
#endif
