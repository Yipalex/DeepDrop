import Cocoa

final class AppDelegate: NSObject, NSApplicationDelegate {
  lazy var updates = AppUpdates()
  var status: StatusBarController?
  var drag: DragMonitor?
  let menu = MenuController()
  lazy var guide = PermissionGuide()
  func applicationDidFinishLaunching(_ notification: Notification) {
    let args = CommandLine.arguments
    trace("Finder access \(FinderAccess.allowed())")
    if let i = args.firstIndex(of: "--demo"), i + 1 < args.count {
      demo(URL(fileURLWithPath: args[i + 1]))
      return
    }
    status = StatusBarController(appDelegate: self)
    updates.status = status
    updates.start()
    drag = DragMonitor(menu)
    if args.contains("--permissions")
      || !UserDefaults.standard.bool(forKey: PermissionGuide.completedKey)
      || !FinderAccess.allowed()
    {
      guide.show()
    }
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
          at: dir.appendingPathComponent("Clients").appendingPathComponent(name),
          withIntermediateDirectories: true)
      }
      for m in ["August", "September", "October", "November"] {
        try Data().write(
          to: dir.appendingPathComponent("Clients/Juniper Studio/2026/Invoices/Invoice \(m).pdf"))
      }
      for (name, n) in [
        ("Aster Health", 8), ("Bolt Coffee", 6), ("Juniper Studio/2025", 5),
        ("Juniper Studio/2026/Contracts", 1), ("Juniper Studio/2026/Receipts", 2),
        ("Juniper Studio/Brand assets", 1), ("Northwind", 3), ("Orbit Labs", 4),
      ] {
        for index in 1...n {
          try Data().write(to: dir.appendingPathComponent("Clients/\(name)/Sample \(index).txt"))
        }
      }
      let sample = dir.appendingPathComponent("Invoice December.pdf")
      try Data().write(to: sample)
      demo(dir.appendingPathComponent("Clients"), sample: sample)
      // Finder may now show the demo folder. Leave cleanup to the system temporary directory.
    } catch { NSAlert(error: error).runModal() }
  }
  func demo(_ url: URL, sample: URL? = nil) {
    guard !menu.busy, let screen = NSScreen.main?.visibleFrame else { return }
    menu.begin([])
    menu.demo = true
    let id = menu.session
    menu.open(url, at: CGRect(x: screen.maxX - 90, y: screen.maxY - 130, width: 60, height: 60))
    for (i, name) in ["Juniper Studio", "2026", "Invoices", ""].enumerated() {
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.6 * Double(i + 1)) { [menu] in
        guard menu.session == id, let c = menu.columns.last else { return }
        let index = c.entries.firstIndex { $0.name == name } ?? 0
        menu.track(CGPoint(x: c.panel.frame.midX, y: c.panel.frame.minY + c.entryRect(index).midY))
      }
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 3.1) { [menu] in
      if menu.session == id, let c = menu.columns.last, c.leaf {
        c.confirm(URL(fileURLWithPath: "Invoice December.pdf"), name: "Invoice December.pdf")
      }
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 4.3) { [menu] in
      if menu.session == id {
        let last = menu.columns.last
        menu.clear()
        if let sample, let last, last.leaf,
          let receipt = try? TransferReceipt(sample, to: last.folder, copy: false)
        {
          menu.presentReceipt(
            [receipt], target: last.folder,
            near: CGPoint(x: last.panel.frame.midX, y: last.panel.frame.maxY - 40))
        }
      }
      if CommandLine.arguments.contains("--demo") {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) { NSApp.terminate(nil) }
      }
    }
  }
}
