import AppKit

enum CommonLocation: Int, CaseIterable {
  case desktop, downloads, documents
  var title: String {
    switch self {
    case .desktop: return "桌面"
    case .downloads: return "下载"
    case .documents: return "文稿"
    }
  }
  var directory: FileManager.SearchPathDirectory {
    switch self {
    case .desktop: return .desktopDirectory
    case .downloads: return .downloadsDirectory
    case .documents: return .documentDirectory
    }
  }
  // Only probe a location after an explicit selection. No names are retained.
  func check() -> Bool {
    guard let url = FileManager.default.urls(for: directory, in: .userDomainMask).first,
      let dir = opendir(url.path)
    else { return false }
    defer { closedir(dir) }
    errno = 0
    return readdir(dir) != nil || errno == 0
  }
}

final class PermissionGuide: NSObject, NSWindowDelegate {
  static let completedKey = "permissionGuideShown.v1"
  private let panel = NSPanel(
    contentRect: NSRect(x: 0, y: 0, width: 496, height: 476),
    styleMask: [.titled, .closable], backing: .buffered, defer: false)
  private let state = NSTextField(labelWithString: "")
  private let request = NSButton()
  private let check = NSButton()
  private let finish = NSButton()
  private var choices: [NSButton] = []
  private var timer: Timer?
  private var checking = false
  private var requested = false
  private var targeted: Bool {
    if #available(macOS 27.3, *) { return true }
    return false
  }

  override init() {
    super.init()
    panel.title = "DeepDrop · 权限与隐私"
    panel.isReleasedWhenClosed = false
    panel.hidesOnDeactivate = false
    panel.delegate = self
    let content = panel.contentView!
    func place(_ view: NSView, _ x: CGFloat, _ top: CGFloat, _ width: CGFloat, _ height: CGFloat) {
      view.frame = NSRect(
        x: x, y: content.bounds.height - top - height, width: width, height: height)
      content.addSubview(view)
    }
    func label(
      _ value: String, _ top: CGFloat, _ height: CGFloat, _ size: CGFloat = 13,
      _ strong: Bool = false
    ) {
      let text = NSTextField(wrappingLabelWithString: value)
      text.font = .systemFont(ofSize: size, weight: strong ? .semibold : .regular)
      text.textColor = strong ? .labelColor : .secondaryLabelColor
      place(text, 26, top, 444, height)
    }
    func action(
      _ b: NSButton, _ name: String, _ selector: Selector, _ x: CGFloat, _ top: CGFloat,
      _ width: CGFloat
    ) {
      b.title = name
      b.target = self
      b.action = selector
      b.bezelStyle = .rounded
      place(b, x, top, width, 32)
    }
    label("让 DeepDrop 识别文件夹", 22, 32, 22, true)
    label("只开启你需要的权限。无需完全磁盘访问。", 58, 22)
    label("1   识别访达中的文件夹", 99, 24, 15, true)
    label(
      targeted
        ? "在「系统与 App 保护覆盖」点 DeepDrop 右侧的 ⓘ，只选「访达」。若没有此项，点左下角 ＋ 添加当前版本。"
        : "在「隐私与安全 → 辅助功能」中开启 DeepDrop。这个系统版本无法单独授权访达，DeepDrop 只用它识别访达文件夹。", 128, 48)
    state.font = .systemFont(ofSize: 13, weight: .medium)
    place(state, 26, 181, 175, 22)
    action(request, "去授权访达…", #selector(ask), 184, 174, 146)
    action(NSButton(), "定位当前版本", #selector(revealApp), 334, 174, 139)
    let line = NSBox()
    line.boxType = .separator
    place(line, 26, 221, 444, 1)
    label("2   提前检查常用位置（可选）", 243, 24, 15, true)
    label("系统按位置分别询问，通常无需逐个授权子文件夹。只勾选你常用的位置，再点「检查所选位置」。其余位置可在首次使用时授权。", 271, 48)
    for location in CommonLocation.allCases {
      let b = NSButton(
        checkboxWithTitle: location.title, target: self, action: #selector(selectionChanged))
      place(b, 26 + CGFloat(location.rawValue) * 148, 327, 146, 24)
      choices.append(b)
    }
    action(check, "检查所选位置", #selector(checkSelected), 20, 365, 140)
    check.isEnabled = false
    action(NSButton(), "管理文件与文件夹…", #selector(filesSettings), 163, 365, 170)
    action(finish, "完成", #selector(done), 367, 420, 106)
    finish.keyEquivalent = "\r"
    panel.center()
  }

  func show() {
    refresh()
    timer?.invalidate()
    timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
      self?.refresh()
    }
    NSApp.activate(ignoringOtherApps: true)
    panel.makeKeyAndOrderFront(nil)
  }

  func windowWillClose(_ notification: Notification) {
    timer?.invalidate()
    timer = nil
    UserDefaults.standard.set(true, forKey: Self.completedKey)
  }

  private func refresh() {
    let allowed = FinderAccess.allowed()
    if allowed { requested = false }
    state.stringValue = allowed ? "✓ 访达可用" : (requested ? "请在系统设置中授权" : "尚未授权访达")
    state.textColor = allowed ? .systemGreen : .secondaryLabelColor
    request.title = allowed ? "管理访达权限…" : "去授权访达…"
    finish.title = allowed ? "完成" : "稍后设置"
  }
  @objc private func done() { panel.close() }
  @objc private func ask() {
    // The targeted AX request can register the app without presenting a dialog.
    if targeted && !FinderAccess.allowed() {
      requested = true
      FinderAccess.allowed(prompt: true)
    }
    refresh()
    open("Privacy_Accessibility")
  }
  @objc private func revealApp() {
    NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
  }
  @objc private func filesSettings() { open("Privacy_FilesAndFolders") }
  private func open(_ page: String) {
    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?" + page) {
      if NSWorkspace.shared.open(url) { return }
    }
    let alert = NSAlert()
    alert.messageText = "请手动打开「系统设置 → 隐私与安全」"
    alert.informativeText =
      page == "Privacy_FilesAndFolders"
      ? "选择「文件与文件夹」。" : (targeted ? "选择「系统与 App 保护覆盖」，为 DeepDrop 选择访达。" : "选择「辅助功能」，开启 DeepDrop。")
    alert.beginSheetModal(for: panel)
  }

  @objc private func selectionChanged() {
    check.isEnabled = !checking && choices.contains { $0.state == .on }
  }
  @objc private func checkSelected() {
    guard !checking else { return }
    checking = true
    selectionChanged()
    choices.forEach { $0.isEnabled = false }
    finish.isEnabled = false
    panel.standardWindowButton(.closeButton)?.isEnabled = false
    let selected = CommonLocation.allCases.filter { choices[$0.rawValue].state == .on }
    checkNext(selected[...])
  }
  private func checkNext(_ remaining: ArraySlice<CommonLocation>) {
    guard let location = remaining.first else {
      checking = false
      choices.forEach { $0.isEnabled = true }
      finish.isEnabled = true
      panel.standardWindowButton(.closeButton)?.isEnabled = true
      selectionChanged()
      return
    }
    let button = choices[location.rawValue]
    button.title = location.title + " · 检查中"
    DispatchQueue.global(qos: .userInitiated).async {
      let ok = location.check()
      DispatchQueue.main.async {
        button.title = location.title + (ok ? " · 可访问" : " · 无法访问")
        button.state = .off
        self.checkNext(remaining.dropFirst())
      }
    }
  }
}
