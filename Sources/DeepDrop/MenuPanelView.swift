import Cocoa

final class Target: NSView {
  weak var manager: MenuController?
  override init(frame: NSRect) {
    super.init(frame: frame)
    registerForDraggedTypes([.fileURL])
  }
  required init?(coder: NSCoder) { fatalError() }
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
  override func hitTest(_ point: NSPoint) -> NSView? {
    if manager?.browsing == true { return bounds.contains(point) ? self : nil }
    return super.hitTest(point)
  }
  override func mouseDown(with event: NSEvent) {
    guard let manager, manager.browsing else { return }
    manager.pressed = true
    manager.track(NSEvent.mouseLocation)
  }
  override func mouseDragged(with event: NSEvent) {
    if manager?.pressed == true { manager?.track(NSEvent.mouseLocation) }
  }
  override func mouseUp(with event: NSEvent) {
    manager?.release(at: NSEvent.mouseLocation)
  }
  override func draw(_ dirtyRect: NSRect) {
    NSColor.white.withAlphaComponent(0.01).setFill()
    dirtyRect.fill()
  }
  override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
    if !subviews.isEmpty, let file = manager?.files.first {
      let image = file.hasDirectoryPath ? SmallIcon.dragFolder : SmallIcon.dragFile
      let p = convert(sender.draggingLocation, from: nil)
      sender.draggingFormation = .none
      sender.enumerateDraggingItems(
        options: [], for: self, classes: [NSURL.self], searchOptions: [:]
      ) { item, i, _ in
        let offset = CGFloat(min(i, 3)) * 2
        item.setDraggingFrame(
          CGRect(x: p.x + 9 + offset, y: p.y - 34 - offset, width: 28, height: 28), contents: image)
      }
    }
    return draggingUpdated(sender)
  }
  override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
    guard let manager, manager.active, !manager.browsing, let window else { return [] }
    manager.track(window.convertPoint(toScreen: sender.draggingLocation))
    return manager.operation(sender)
  }
  override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool {
    sender.animatesToDestination = false
    return manager?.active == true && manager?.browsing == false
  }
  override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
    guard let window else { return false }
    return manager?.accept(sender, at: window.convertPoint(toScreen: sender.draggingLocation))
      ?? false
  }
}

func floating(_ frame: CGRect, manager: MenuController, glass: Bool) -> NSPanel {
  let w = NSPanel(
    contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
    defer: false)
  w.isOpaque = false
  w.backgroundColor = .clear
  w.level = .popUpMenu
  w.isReleasedWhenClosed = false
  w.hidesOnDeactivate = false
  w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
  w.hasShadow = glass
  w.animationBehavior = .none
  let view = Target(frame: CGRect(origin: .zero, size: frame.size))
  view.manager = manager
  view.wantsLayer = true
  w.contentView = view
  if glass {
    let blur = NSVisualEffectView(frame: view.bounds)
    blur.material = .hudWindow
    blur.appearance = NSAppearance(named: .darkAqua)
    blur.blendingMode = .behindWindow
    blur.state = .active
    blur.autoresizingMask = [.width, .height]
    blur.wantsLayer = true
    blur.layer?.cornerRadius = 12
    blur.layer?.cornerCurve = .continuous
    blur.layer?.masksToBounds = true
    blur.layer?.borderColor = NSColor.white.withAlphaComponent(0.28).cgColor
    blur.layer?.borderWidth = 0.75
    view.addSubview(blur)
  }
  return w
}

let rh = Config.rowHeight
final class Column {
  let folder: URL
  let entries: [Entry]
  let panel: NSPanel
  var surface: NSView { panel.contentView!.subviews[0] }
  let count: Int
  var leaf: Bool { entries.first?.folder != true }
  var offset = 0
  var aimOrigin = CGPoint.zero
  var aimTime = Date.distantPast
  var dimmed = false
  var selected: Int?
  var inserted = false
  let canvas = MenuCanvas()
  let preview: Bool
  var left: Bool
  let screen: CGRect
  init(
    _ url: URL, _ list: [Entry], anchor: CGRect, leftward: Bool, screen: CGRect,
    manager: MenuController
  ) {
    preview = manager.browsing
    folder = url
    entries = list
    self.screen = screen
    count = min(Config.maxVisibleRows, list.count, Int((screen.height - 40) / rh))
    let folders = list.first?.folder == true
    let font = NSFont.systemFont(ofSize: Config.fontSize)
    let width =
      list.prefix(80).map {
        ($0.name as NSString).size(withAttributes: [.font: font]).width
      }.max() ?? 0
    let w = ceil(min(322, max(folders ? 162 : 246, width + (folders ? 70 : 110))))
    let h = CGFloat(max(count, 1)) * rh + 8
    left = leftward ? anchor.minX - w >= screen.minX : anchor.maxX + w > screen.maxX
    let x = left ? anchor.minX - w : anchor.maxX
    let y = anchor.midY + rh / 2 + 4 - h
    let box = CGRect(
      x: max(screen.minX, min(x, screen.maxX - w)), y: max(screen.minY, min(y, screen.maxY - h)),
      width: w, height: h)
    panel = floating(box, manager: manager, glass: true)
    canvas.column = self
    canvas.frame = surface.bounds
    canvas.autoresizingMask = [.width, .height]
    surface.addSubview(canvas)
    panel.alphaValue = 0
    panel.orderFrontRegardless()
    trace("column \(url.lastPathComponent) \(panel.frame)")
    if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
      let a = CABasicAnimation(keyPath: "transform.scale")
      a.fromValue = Config.menuAppearScaleFrom
      a.toValue = 1
      a.duration = Config.menuAppearDuration
      surface.layer?.add(a, forKey: "scale")
    }
    NSAnimationContext.runAnimationGroup { ctx in
      ctx.duration = Config.menuAppearDuration
      panel.animator().alphaValue = 1
    }
  }
  func rowRect(_ index: Int) -> CGRect {
    CGRect(
      x: 4, y: panel.frame.height - 4 - rh * CGFloat(index + 1), width: panel.frame.width - 8,
      height: rh)
  }
  func index(_ p: CGPoint) -> Int? {
    guard !leaf else { return nil }
    return max(0, min(count - 1, Int((panel.frame.maxY - p.y - 4) / rh))) + offset
  }
  func highlight(_ index: Int?, dim: Bool = false) {
    if selected == index && dimmed == dim { return }
    let old = selected
    dimmed = dim
    selected = index
    for i in [old, index].compactMap({ $0 }) { canvas.setNeedsDisplay(rowRect(i - offset)) }
  }
  func rebuild() { canvas.needsDisplay = true }
  func insert() {
    guard !inserted else { return }
    inserted = true
    if count == 0 { return }
    var f = panel.frame
    f.size.height += rh
    f.origin.y = max(screen.minY, f.origin.y - rh)
    panel.setFrame(f, display: true)
    canvas.frame = surface.bounds
    rebuild()
    if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
      let a = CASpringAnimation(keyPath: "transform.translation.y")
      a.fromValue = 9
      a.toValue = 0
      a.stiffness = 420
      a.damping = 36
      a.duration = Config.placeholderSpringDuration
      canvas.layer?.add(a, forKey: "insert")
    }
  }
  func confirm(_ url: URL, name: String) {
    insert()
    canvas.confirmation = name
    canvas.setNeedsDisplay(rowRect(0))
  }
  func hide(_ delay: Double = 0) {
    panel.ignoresMouseEvents = true
    DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [panel] in
      NSAnimationContext.runAnimationGroup(
        { ctx in
          ctx.duration = Config.dismissDuration
          panel.animator().alphaValue = 0
        }, completionHandler: { panel.orderOut(nil) })
    }
  }
}
