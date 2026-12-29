import AppKit

final class DropNotice: NSObject {
  static let duration = 4.0
  private var panel: NSPanel?
  private var expiry: Timer?
  private var onUndo: (() -> Void)?
  private var onReveal: (() -> Void)?

  static func message(for target: URL, copy: Bool, count: Int) -> String {
    let path = target.pathComponents.filter { $0 != "/" }.suffix(4).joined(separator: " › ")
    let prefix = count > 1 ? "\(count) 项" : ""
    return prefix + (copy ? "已复制到 " : "已移到 ") + (path.isEmpty ? "/" : path)
  }

  func show(
    _ message: String, near point: CGPoint, undo: (() -> Void)? = nil,
    reveal: (() -> Void)? = nil
  ) {
    dismiss()
    guard let screen = NSScreen.screens.first(where: { $0.frame.contains(point) }) ?? NSScreen.main
    else { return }
    onUndo = undo
    onReveal = reveal
    let text = NSTextField(labelWithString: message)
    text.font = .systemFont(ofSize: 13, weight: .medium)
    text.textColor = .white
    text.lineBreakMode = .byTruncatingMiddle
    text.toolTip = message
    let icon = NSImageView(
      image: NSImage(systemSymbolName: "checkmark.circle.fill", accessibilityDescription: nil)!)
    icon.contentTintColor = .white
    var views: [NSView] = [icon, text]
    func button(_ label: String, _ action: Selector) -> NSButton {
      let b = NSButton(title: label, target: self, action: action)
      b.isBordered = false
      b.attributedTitle = NSAttributedString(
        string: "  " + label + "  ",
        attributes: [
          .foregroundColor: NSColor.white, .font: NSFont.systemFont(ofSize: 12, weight: .medium),
        ])
      b.wantsLayer = true
      b.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.14).cgColor
      b.layer?.cornerRadius = 7
      b.heightAnchor.constraint(equalToConstant: 23).isActive = true
      return b
    }
    if undo != nil { views.append(button("撤销", #selector(undoAction))) }
    if reveal != nil { views.append(button("在访达中显示", #selector(revealAction))) }
    let close = button("×", #selector(dismiss))
    close.layer?.backgroundColor = nil
    close.setAccessibilityLabel("关闭")
    views.append(close)
    let row = NSStackView(views: views)
    row.spacing = 9
    row.alignment = .centerY
    text.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    let area = screen.visibleFrame.insetBy(dx: 10, dy: 10)
    let width = min(area.width, 650, ceil(row.fittingSize.width) + 34)
    let rect = CGRect(
      x: max(area.minX, min(point.x - width / 2, area.maxX - width)),
      y: max(area.minY, min(point.y - 64, area.maxY - 40)), width: width, height: 40)
    let w = NSPanel(
      contentRect: rect, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
      defer: false)
    w.isOpaque = false
    w.backgroundColor = .clear
    w.level = .popUpMenu
    w.isReleasedWhenClosed = false
    w.hidesOnDeactivate = false
    w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    w.hasShadow = true
    let glass = NSVisualEffectView(frame: CGRect(origin: .zero, size: rect.size))
    glass.material = .popover
    glass.state = .active
    glass.appearance = NSAppearance(named: .darkAqua)
    glass.blendingMode = .behindWindow
    glass.wantsLayer = true
    glass.layer?.cornerRadius = 14
    glass.layer?.masksToBounds = true
    glass.layer?.borderColor = NSColor.white.withAlphaComponent(0.28).cgColor
    glass.layer?.borderWidth = 0.8
    w.contentView = glass
    row.translatesAutoresizingMaskIntoConstraints = false
    glass.addSubview(row)
    NSLayoutConstraint.activate([
      row.leadingAnchor.constraint(equalTo: glass.leadingAnchor, constant: 14),
      row.trailingAnchor.constraint(equalTo: glass.trailingAnchor, constant: -12),
      row.centerYAnchor.constraint(equalTo: glass.centerYAnchor),
    ])
    panel = w
    w.orderFrontRegardless()
    let timer = Timer(timeInterval: Self.duration, repeats: false) { [weak self] _ in
      self?.dismiss()
    }
    expiry = timer
    RunLoop.main.add(timer, forMode: .common)
  }

  @objc private func undoAction() {
    let action = onUndo
    dismiss()
    action?()
  }
  @objc private func revealAction() {
    let action = onReveal
    dismiss()
    action?()
  }
  @objc func dismiss() {
    expiry?.invalidate()
    expiry = nil
    panel?.orderOut(nil)
    panel = nil
    onUndo = nil
    onReveal = nil
  }
}
