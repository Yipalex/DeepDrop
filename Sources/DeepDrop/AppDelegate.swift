import Cocoa

final class AppDelegate: NSObject, NSApplicationDelegate {
  var status: StatusBarController?
  var drag: DragMonitor?
  let menu = MenuController()
  func applicationDidFinishLaunching(_ notification: Notification) {
    let args = CommandLine.arguments
    trace("Finder access \(FinderAccess.allowed())")
    if let i = args.firstIndex(of: "--demo"), i + 1 < args.count {
      demo(URL(fileURLWithPath: args[i + 1]))
      return
    }
    status = StatusBarController(appDelegate: self)
    drag = DragMonitor(menu)
    if !FinderAccess.allowed() { FinderAccess.allowed(prompt: true) }
  }
  func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool
  {
    status?.showSettings()
    return false
  }
  func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    menu.busy ? .terminateCancel : .terminateNow
  }
  func runDemo() {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    do {
      for name in [
        "Archive", "Aster Health", "Bolt Coffee", "Juniper Studio/2025",
        "Juniper Studio/2026/Briefs", "Juniper Studio/2026/Contracts",
        "Juniper Studio/2026/Invoices", "Juniper Studio/2026/Receipts",
        "Juniper Studio/Brand assets", "Juniper Studio/Meeting notes", "Juniper Studio/Shoots",
        "Northwind", "Orbit Labs",
      ] {
        try FileManager.default.createDirectory(
          at: dir.appendingPathComponent(name), withIntermediateDirectories: true)
      }
      for m in ["August", "September", "October", "November"] {
        try Data().write(
          to: dir.appendingPathComponent("Juniper Studio/2026/Invoices/Invoice \(m).pdf"))
      }
      demo(dir)
      DispatchQueue.main.asyncAfter(deadline: .now() + 8) {
        try? FileManager.default.removeItem(at: dir)
      }
    } catch { NSAlert(error: error).runModal() }
  }
  func demo(_ url: URL) {
    guard !menu.busy, let screen = NSScreen.main?.visibleFrame else { return }
    menu.begin([])
    menu.demo = true
    let id = menu.session
    menu.open(url, at: CGRect(x: screen.maxX - 90, y: screen.maxY - 130, width: 60, height: 60))
    for (i, name) in ["Juniper Studio", "2026", "Invoices", ""].enumerated() {
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.6 * Double(i + 1)) { [menu] in
        guard menu.session == id, let c = menu.columns.last else { return }
        let index = c.entries.firstIndex { $0.name == name } ?? 0
        menu.track(CGPoint(x: c.panel.frame.midX, y: c.panel.frame.maxY - 18 - CGFloat(index) * rh))
      }
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 3.1) { [menu] in
      if menu.session == id, let c = menu.columns.last, c.leaf {
        c.confirm(URL(fileURLWithPath: "Invoice December.pdf"), name: "Invoice December.pdf")
      }
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 4.3) { [menu] in
      if menu.session == id { menu.clear() }
      if CommandLine.arguments.contains("--demo") {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) { NSApp.terminate(nil) }
      }
    }
  }
}
