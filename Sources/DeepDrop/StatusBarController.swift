import AppKit
import ServiceManagement

/// Menu-bar status item with settings.
final class StatusBarController: NSObject, NSMenuDelegate {
  private weak var access: NSMenuItem?
  func menuNeedsUpdate(_ menu: NSMenu) {
    if menu.items.isEmpty { populate(menu) }
    access?.title = accessibilityStatusTitle()
  }

  private var statusItem: NSStatusItem?
  private static let hiddenKey = "hideMenuBarIcon"
  private var settings: NSPanel?
  private weak var loginButton: NSButton?
  private var visibilityButton: NSButton?
  private var showsIcon: Bool { !UserDefaults.standard.bool(forKey: Self.hiddenKey) }

  private func setIconVisible(_ visible: Bool) {
    UserDefaults.standard.set(!visible, forKey: Self.hiddenKey)
    visibilityButton?.state = visible ? .on : .off
    if visible {
      if statusItem == nil { setup() }
    } else if let item = statusItem {
      NSStatusBar.system.removeStatusItem(item)
      statusItem = nil
    }
  }

  @objc private func toggleIcon() { setIconVisible(!showsIcon) }

  @objc func showSettings() {
    if settings == nil {
      let panel = NSPanel(
        contentRect: NSRect(x: 0, y: 0, width: 390, height: 212),
        styleMask: [.titled, .closable], backing: .buffered, defer: false)
      panel.title = "DeepDrop 设置"
      panel.isReleasedWhenClosed = false
      panel.hidesOnDeactivate = false
      panel.center()
      let icon = NSButton(
        checkboxWithTitle: "在菜单栏显示 DeepDrop 图标", target: self, action: #selector(toggleIcon))
      visibilityButton = icon
      let help = NSTextField(
        wrappingLabelWithString: "隐藏后仍可拖放和按住 Option 浏览。\n再次打开 DeepDrop 即可回到这里。")
      help.font = .systemFont(ofSize: 12)
      help.textColor = .secondaryLabelColor
      let login = NSButton(
        checkboxWithTitle: "登录时启动", target: self, action: #selector(toggleLoginButton(_:)))
      loginButton = login
      login.state = isLaunchAtLoginEnabled ? .on : .off
      let access = NSButton(
        title: "管理权限…", target: self, action: #selector(openAccessibilitySettings))
      let demo = NSButton(title: "演示", target: self, action: #selector(runDemo))
      let exit = NSButton(title: "退出 DeepDrop", target: self, action: #selector(quit))
      let buttons = NSStackView(views: [access, demo, exit])
      buttons.spacing = 8
      let stack = NSStackView(views: [icon, help, login, buttons])
      stack.orientation = .vertical
      stack.alignment = .leading
      stack.spacing = 15
      stack.translatesAutoresizingMaskIntoConstraints = false
      panel.contentView!.addSubview(stack)
      NSLayoutConstraint.activate([
        stack.leadingAnchor.constraint(equalTo: panel.contentView!.leadingAnchor, constant: 24),
        stack.centerYAnchor.constraint(equalTo: panel.contentView!.centerYAnchor),
      ])
      settings = panel
    }
    visibilityButton?.state = showsIcon ? .on : .off
    NSApp.activate(ignoringOtherApps: true)
    settings?.makeKeyAndOrderFront(nil)
  }

  @objc private func toggleLoginButton(_ button: NSButton) {
    toggleLaunchAtLogin()
    button.state = isLaunchAtLoginEnabled ? .on : .off
  }

  private weak var appDelegate: AppDelegate?

  init(appDelegate: AppDelegate) {
    self.appDelegate = appDelegate
    super.init()
    if showsIcon { setup() }
  }

  private func setup() {
    if statusItem == nil {
      statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    }
    guard let button = statusItem?.button else { return }

    let symbol = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
      let path = NSBezierPath()
      path.lineCapStyle = .round
      path.lineJoinStyle = .round
      path.lineWidth = 1.6
      path.move(to: NSPoint(x: 9, y: 16))
      path.line(to: NSPoint(x: 9, y: 6))
      path.move(to: NSPoint(x: 5, y: 10))
      path.line(to: NSPoint(x: 9, y: 6))
      path.line(to: NSPoint(x: 13, y: 10))
      path.move(to: NSPoint(x: 3, y: 2.5))
      path.line(to: NSPoint(x: 15, y: 2.5))
      NSColor.black.setStroke()
      path.stroke()
      return true
    }
    symbol.isTemplate = true
    button.image = symbol
    button.setAccessibilityLabel("DeepDrop")
    statusItem?.isVisible = true

    let menu = NSMenu()
    menu.delegate = self
    statusItem?.menu = menu
  }
  private func populate(_ menu: NSMenu) {
    menu.addItem(withTitle: "DeepDrop", action: nil, keyEquivalent: "").isEnabled = false
    menu.addItem(NSMenuItem.separator())

    menu.addItem(withTitle: "按住 ⌥ 浏览，松开鼠标打开文件夹", action: nil, keyEquivalent: "").isEnabled = false
    // Accessibility status
    let axItem = NSMenuItem(
      title: accessibilityStatusTitle(),
      action: #selector(openAccessibilitySettings),
      keyEquivalent: "")
    axItem.target = self
    menu.addItem(axItem)
    access = axItem
    menu.delegate = self

    menu.addItem(NSMenuItem.separator())

    let preferences = NSMenuItem(title: "设置…", action: #selector(showSettings), keyEquivalent: ",")
    preferences.target = self
    menu.addItem(preferences)
    // Launch at login
    let launchItem = NSMenuItem(
      title: "登录时启动",
      action: #selector(toggleLaunchAtLogin),
      keyEquivalent: "")
    launchItem.target = self
    launchItem.state = isLaunchAtLoginEnabled ? .on : .off
    menu.addItem(launchItem)

    menu.addItem(NSMenuItem.separator())

    // Demo mode
    let demoItem = NSMenuItem(
      title: "运行演示模式…",
      action: #selector(runDemo),
      keyEquivalent: "d")
    demoItem.target = self
    menu.addItem(demoItem)

    menu.addItem(NSMenuItem.separator())

    let quitItem = NSMenuItem(
      title: "退出 DeepDrop",
      action: #selector(quit),
      keyEquivalent: "q")
    quitItem.target = self
    menu.addItem(quitItem)
  }

  private func accessibilityStatusTitle() -> String {
    if FinderAccess.allowed() {
      return "✓ 可访问访达 · 管理权限…"
    } else {
      return "授权访问访达…"
    }
  }

  @objc private func openAccessibilitySettings() {
    if !FinderAccess.allowed() { FinderAccess.allowed(prompt: true) }
    if let url = URL(
      string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
    {
      NSWorkspace.shared.open(url)
    }
  }

  @objc private func toggleLaunchAtLogin() {
    setLaunchAtLogin(!isLaunchAtLoginEnabled)
    loginButton?.state = isLaunchAtLoginEnabled ? .on : .off
    statusItem?.menu?.item(withTitle: "登录时启动")?.state = isLaunchAtLoginEnabled ? .on : .off
  }

  @objc private func runDemo() {
    settings?.orderOut(nil)
    appDelegate?.runDemo()
  }

  @objc private func quit() {
    NSApplication.shared.terminate(nil)
  }

  // MARK: - Launch at login

  private var isLaunchAtLoginEnabled: Bool {
    if #available(macOS 13.0, *) {
      return SMAppService.mainApp.status == .enabled
    }
    return false
  }

  private func setLaunchAtLogin(_ enable: Bool) {
    if #available(macOS 13.0, *) {
      do {
        if enable {
          try SMAppService.mainApp.register()
        } else {
          try SMAppService.mainApp.unregister()
        }
      } catch {
        NSLog("[DeepDrop] Launch at login error: \(error)")
      }
    }
  }
}
