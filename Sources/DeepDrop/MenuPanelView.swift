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

func floating(_ frame: CGRect, manager: MenuController) -> NSPanel {
  let w = FolderSearchPanel(
    contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
    defer: false)
  w.isOpaque = false
  w.backgroundColor = .clear
  w.level = .popUpMenu
  w.isReleasedWhenClosed = false
  w.hidesOnDeactivate = false
  w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
  w.hasShadow = false
  w.animationBehavior = .none
  let view = Target(frame: CGRect(origin: .zero, size: frame.size))
  view.manager = manager
  view.wantsLayer = true
  w.contentView = view
  return w
}

let rh = Config.rowHeight
final class Column {
  let folder: URL
  let allEntries: [Entry]
  private(set) var entries: [Entry]
  var query = ""
  var counts = [String: Int]()
  private var counting = [Operation]()
  private var filtering: Operation?
  private static let searchQueue: OperationQueue = {
    let q = OperationQueue()
    q.maxConcurrentOperationCount = 2
    q.qualityOfService = .userInitiated
    return q
  }()
  let originBox: CGRect?
  let originalBox: CGRect
  func canTarget(_ point: CGPoint) -> Bool {
    guard !unavailable else { return false }
    // When filtering under the pointer, the unused space is not a drop target.
    return query.isEmpty || !panel.frame.contains(point)
      || point.y >= panel.frame.maxY - LiquidGlass.header - 10 - rh * CGFloat(count + extraRows)
  }
  var filteringMessage: String { filtering != nil ? "正在查找…" : "未找到匹配项" }
  var unavailable: Bool { filtering != nil || (!leaf && entries.isEmpty) }
  var searchPanel: FolderSearchPanel? { leaf ? nil : panel as? FolderSearchPanel }
  let panel: NSPanel
  let bridge: NSPanel?
  let anchorY: CGFloat
  weak var manager: MenuController?
  func contains(_ point: CGPoint) -> Bool {
    panel.frame.contains(point) || bridge?.frame.contains(point) == true
  }
  private(set) var count: Int
  var leaf: Bool { allEntries.first?.folder != true }
  var offset = 0
  var aimOrigin = CGPoint.zero
  var aimTime = Date.distantPast
  var dimmed = false
  var selected: Int?
  var inserted = false
  var extraRows: Int { inserted ? 1 : 0 }
  var listTop: CGFloat { panel.frame.maxY - LiquidGlass.header - rh * CGFloat(extraRows) }
  func entryRect(_ index: Int) -> CGRect { rowRect(index - offset + extraRows) }
  // File rows are informational. Only actual directories can be opened or receive a drop.
  func destination(at point: CGPoint) -> URL? {
    guard contains(point), canTarget(point) else { return nil }
    guard let i = index(point), entries[i].folder else { return folder }
    return entries[i].url(in: folder)
  }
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
    allEntries = list
    entries = list
    self.screen = screen
    let folders = list.first?.folder == true
    // Reserve this row before showing the panel so targets never jump under the pointer.
    let pinned = folders && (list.last?.folder == false || !manager.files.isEmpty)
    inserted = pinned
    count = min(Config.maxVisibleRows, list.count, max(1, Int((screen.height - 70) / rh) - (pinned ? 1 : 0)))
    let font = NSFont.systemFont(ofSize: Config.fontSize)
    let width =
      list.prefix(80).map {
        ($0.name as NSString).size(withAttributes: [.font: font]).width
      }.max() ?? 0
    let w = ceil(min(322, max(folders ? 224 : 246, width + (folders ? 106 : 110))))
    let h = CGFloat(max(count, 1) + (pinned ? 1 : 0)) * rh + 10 + LiquidGlass.header
    self.manager = manager
    anchorY = anchor.midY
    let first = manager.columns.isEmpty
    let layout = LiquidGlass.layout(
      anchor: anchor, size: CGSize(width: w, height: h), screen: screen,
      preferLeft: leftward, child: true)
    originalBox = layout.box
    originBox = first && layout.bridge != nil ? anchor : nil
    left = layout.left
    panel = floating(layout.box, manager: manager)
    bridge = layout.bridge.map { floating($0, manager: manager) }
    canvas.column = self
    canvas.frame = panel.contentView!.bounds
    canvas.autoresizingMask = [.width, .height]
    canvas.wantsLayer = true
    panel.contentView!.addSubview(canvas)
    if !manager.demo { searchPanel?.prepare(self) }
  }
  func present() {
    bridge?.orderFrontRegardless()
    panel.orderFrontRegardless()
    if originBox != nil { searchPanel?.focusSearch() }
    updateCounts()
    trace("column \(folder.lastPathComponent) \(panel.frame)")
  }
  func updateCounts() {
    counting.forEach { $0.cancel() }
    counting.removeAll()
    guard !leaf, let manager else { return }
    for (row, entry) in entries.dropFirst(offset).prefix(count).enumerated() where entry.folder && counts[entry.name] == nil {
      counting.append(
        manager.counts.schedule(entry.url(in: folder)) { [weak self] value in
          guard let self else { return }
          self.counts[entry.name] = value
          self.canvas.setNeedsDisplay(self.rowRect(row + self.extraRows))
        })
    }
  }

  func filter(_ text: String) {
    guard !leaf, let manager, manager.active,
      let depth = manager.columns.firstIndex(where: { $0 === self })
    else { return }
    manager.serial += 1
    manager.trim(depth + 1)
    filtering?.cancel()
    filtering = nil
    query = text
    selected = nil
    aimTime = .distantPast
    if text.isEmpty {
      apply(allEntries)
      return
    }
    let task = BlockOperation()
    filtering = task
    rebuild()
    task.addExecutionBlock { [weak self, weak task, allEntries] in
      guard let task else { return }
      var matches = [Entry]()
      for entry in allEntries {
        if task.isCancelled { return }
        if FolderSearch.matches(entry.name, query: text) { matches.append(entry) }
      }
      DispatchQueue.main.async { [weak self] in
        guard let self, self.filtering === task, !task.isCancelled else { return }
        self.filtering = nil
        self.apply(matches)
      }
    }
    Self.searchQueue.addOperation(task)
  }

  private func apply(_ matches: [Entry]) {
    entries = matches
    count = min(Config.maxVisibleRows, entries.count, max(1, Int((screen.height - 70) / rh) - extraRows))
    offset = 0
    var frame = originalBox
    frame.size.height = CGFloat(max(count, 1) + extraRows) * rh + 10 + LiquidGlass.header
    frame.origin.y = min(originalBox.maxY - frame.height, anchorY - rh / 2 - 5)
    let pointer = NSEvent.mouseLocation
    if originalBox.contains(pointer) && !frame.contains(pointer) { frame = originalBox }
    panel.setFrame(frame, display: true)
    manager?.refreshGlass()
    updateCounts()
    rebuild()
  }

  func rowRect(_ index: Int) -> CGRect {
    CGRect(
      x: 4, y: panel.frame.height - LiquidGlass.header - 5 - rh * CGFloat(index + 1),
      width: panel.frame.width - 8,
      height: rh)
  }
  func index(_ p: CGPoint) -> Int? {
    guard !leaf, count > 0, canTarget(p), panel.frame.contains(p), p.y <= listTop - 5
    else { return nil }
    let row = Int((listTop - 5 - p.y) / rh)
    guard row >= 0, row < count else { return nil }
    return row + offset
  }
  func highlight(_ index: Int?, dim: Bool = false) {
    if selected == index && dimmed == dim { return }
    let old = selected
    dimmed = dim
    selected = index
    for i in [old, index].compactMap({ $0 }) { canvas.setNeedsDisplay(entryRect(i)) }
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
    canvas.frame = panel.contentView!.bounds
    manager?.refreshGlass()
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
  func hide(animated: Bool) {
    filtering?.cancel()
    counting.forEach { $0.cancel() }
    bridge?.orderOut(nil)
    panel.ignoresMouseEvents = true
    guard animated else {
      panel.orderOut(nil)
      return
    }
    let panel = self.panel
    NSAnimationContext.runAnimationGroup(
      { ctx in
        ctx.duration = Config.dismissDuration
        panel.animator().alphaValue = 0
      }, completionHandler: { panel.orderOut(nil) })
  }
}
