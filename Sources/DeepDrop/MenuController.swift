import Cocoa

func trace(_ message: @autoclosure () -> String) {
  if CommandLine.arguments.contains("--verbose") { NSLog("%@", message()) }
}
final class MenuController {
  let counts = FolderCounts()
  let notice = DropNotice()
  var active = false
  var files = [URL]()
  var columns = [Column]()
  private var glass: GlassBackdrop?
  func refreshGlass(opening: Bool = false) {
    if columns.isEmpty {
      glass?.close()
      glass = nil
    } else {
      if glass == nil { glass = GlassBackdrop() }
      glass?.update(columns, opening: opening)
    }
  }
  var shield: NSPanel?
  var root: URL?

  private var scan: Progress?
  var serial = 0 {
    didSet {
      scan?.cancel()
      scan = nil
    }
  }
  var session = 0
  var lastInside = Date()
  var lastScroll = Date.distantPast
  var crossVolume = false
  var busy = false
  var demo = false
  var browsing = false
  var pressed = false
  func browseTarget(at p: CGPoint) -> URL? {
    guard active, browsing else { return nil }
    if let c = columns.last(where: { $0.contains(p) }) {
      return c.destination(at: p)
    }
    return shield?.frame.contains(p) == true ? root : nil
  }
  func release(at p: CGPoint) {
    guard browsing, pressed else { return }
    let target = browseTarget(at: p)
    clear()
    if let target {
      trace("browse open \(target.lastPathComponent)")
      if !NSWorkspace.shared.open(target) { NSSound.beep() }
    }
  }
  let io = DispatchQueue(label: "deepdrop.directory", qos: .userInitiated)
  func begin(_ urls: [URL]) {
    clear()
    notice.dismiss()
    active = true
    files = urls
    lastScroll = .distantPast
    trace("begin \(urls.count)")
  }
  func clear() {
    session += 1
    active = false
    browsing = false
    pressed = false
    demo = false
    files = []
    reset()
  }
  func trim(_ n: Int) {
    guard n < columns.count else { return }
    for c in columns.dropFirst(n) {
      c.hide(animated: n == 0)
    }
    columns.removeLast(columns.count - n)
    refreshGlass()
  }
  func reset() {
    serial += 1

    root = nil
    shield?.orderOut(nil)
    shield = nil
    trim(0)
  }
  func open(_ url: URL, at frame: CGRect) {
    guard active, root != url,
      let screen = NSScreen.screens.first(where: {
        $0.frame.contains(CGPoint(x: frame.midX, y: frame.midY))
      })
    else { return }
    reset()
    root = url
    lastInside = Date()
    let bounds = screen.visibleFrame.insetBy(dx: 4, dy: 4)
    var hit = frame
    let mouse = NSEvent.mouseLocation
    if frame.contains(mouse) && frame.width > 76 {
      hit.origin.x = mouse.x - 32
      hit.size.width = 64
    }
    let anchor = LiquidGlass.origin(hit, screen: bounds)
    let overlay = floating(anchor, manager: self)
    let icon = NSImageView(frame: CGRect(origin: .zero, size: anchor.size).insetBy(dx: 5, dy: 5))
    icon.image = SmallIcon.dragFolder
    icon.imageScaling = .scaleProportionallyUpOrDown
    overlay.contentView?.addSubview(icon)
    shield = overlay
    overlay.orderFrontRegardless()
    load(url, anchor: anchor, left: frame.midX > bounds.midX, screen: bounds, depth: 0)
  }
  func load(_ url: URL, anchor: CGRect, left: Bool, screen: CGRect, depth: Int) {
    serial += 1
    let id = serial

    let sources = files
    let task = Progress(totalUnitCount: 1)
    scan = task
    io.async {
      guard !task.isCancelled else { return }
      let result = Result { try directory(url, cancelled: { task.isCancelled }) }
      guard !task.isCancelled else { return }
      let targetID = try? url.resourceValues(forKeys: [.volumeIdentifierKey]).volumeIdentifier
      let cross = sources.contains { src in
        guard let a = try? src.resourceValues(forKeys: [.volumeIdentifierKey]).volumeIdentifier,
          let b = targetID
        else { return true }
        return !a.isEqual(b)
      }
      guard !task.isCancelled else { return }
      DispatchQueue.main.async {
        guard self.active, self.serial == id, self.columns.count == depth else { return }

        guard let list = try? result.get() else {
          if depth == 0 { self.reset() }
          NSSound.beep()
          return
        }
        self.crossVolume = cross
        self.columns.append(
          Column(url, list, anchor: anchor, leftward: left, screen: screen, manager: self))
        self.columns.last?.present()
        self.refreshGlass(opening: true)
      }
    }
  }
  func inside(_ p: CGPoint) -> Bool {
    shield?.frame.contains(p) == true || columns.contains { $0.contains(p) }
  }
  func track(_ p: CGPoint) {
    guard active else { return }
    guard let k = columns.lastIndex(where: { $0.contains(p) }) else {
      if shield?.frame.contains(p) == true {
        columns.first?.searchPanel?.focusSearch()
        lastInside = Date()
      } else if root != nil && Date().timeIntervalSince(lastInside) > Config.leaveDismissDelay {
        reset()
      }
      return
    }
    lastInside = Date()
    let c = columns[k]
    for i in 0..<k {
      let parent = columns[i]
      parent.highlight(parent.selected, dim: i + 1 < k || !c.leaf)
    }
    guard c.panel.frame.contains(p) else { return }
    c.searchPanel?.focusSearch()
    guard c.canTarget(p) else { return }
    guard !c.leaf else {
      if !browsing { c.insert() }
      return
    }
    let f = c.panel.frame
    guard p.y <= f.maxY - LiquidGlass.header else { return }
    // Keep the current branch while crossing adjacent rows toward its submenu.
    if c.index(p) == c.selected {
      c.aimOrigin = p
      c.aimTime = Date()
    } else if k + 1 < columns.count, Date().timeIntervalSince(c.aimTime) < 0.23 {
      let child = columns[k + 1].panel.frame
      let edge = child.midX > f.midX ? f.maxX : f.minX
      let dx = p.x - c.aimOrigin.x
      if abs(dx) > 2 && dx * (edge - c.aimOrigin.x) > 0 {
        let projectedY = c.aimOrigin.y + (p.y - c.aimOrigin.y) * (edge - c.aimOrigin.x) / dx
        if projectedY >= child.minY - 16 && projectedY <= child.maxY + 16 { return }
      }
    }
    let step = p.y <= c.listTop - 5 && p.y > c.listTop - 12 ? -1 : (p.y < f.minY + 12 ? 1 : 0)
    if step != 0, c.offset + step >= 0, c.offset + step + c.count <= c.entries.count,
      Date().timeIntervalSince(lastScroll) > 0.12
    {
      lastScroll = Date()
      serial += 1
      trim(k + 1)
      c.offset += step
      c.updateCounts()
      c.selected = nil
      c.rebuild()
    }
    guard let i = c.index(p), c.entries[i].folder else {
      if c.selected != nil || k + 1 < columns.count {
        serial += 1
        trim(k + 1)
        c.highlight(nil)
      }
      return
    }
    if c.selected == i {
      c.highlight(i)
      return
    }
    serial += 1

    trim(k + 1)
    c.aimOrigin = p
    c.aimTime = Date()
    c.highlight(i)
    let token = serial
    DispatchQueue.main.asyncAfter(deadline: .now() + Config.submenuDwellDelay) { [weak self, weak c] in
      guard let self, let c, self.active, self.serial == token, c.selected == i else { return }
      let anchor = c.panel.convertToScreen(c.entryRect(i).insetBy(dx: -4, dy: 0))
      self.load(
        c.entries[i].url(in: c.folder), anchor: anchor, left: c.left, screen: c.screen, depth: k + 1
      )
    }
  }
  func operation(_ sender: NSDraggingInfo) -> NSDragOperation {
    if let window = sender.draggingDestinationWindow {
      let point = window.convertPoint(toScreen: sender.draggingLocation)
      if let c = columns.last(where: { $0.contains(point) }), !c.canTarget(point) { return [] }
    }
    let mask = sender.draggingSourceOperationMask
    if crossVolume || NSEvent.modifierFlags.contains(.option) {
      return mask.contains(.copy) ? .copy : []
    }
    if mask.contains(.move) { return .move }
    if mask.contains(.copy) { return .copy }
    return mask.contains(.generic) ? .generic : []
  }
  func accept(_ sender: NSDraggingInfo, at p: CGPoint) -> Bool {
    let op = operation(sender)
    guard active, !browsing, !demo, !busy, !op.isEmpty, inside(p),
      let urls = sender.draggingPasteboard.readObjects(
        forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
      !urls.isEmpty, urls.map({ $0.path }) == files.map({ $0.path }), var dest = root
    else { return false }
    if let c = columns.last(where: { $0.contains(p) }) {
      guard let target = c.destination(at: p) else { return false }
      dest = target
    }
    trace("drop \(dest.lastPathComponent) op=\(op.rawValue)")
    active = false
    busy = true
    serial += 1
    let token = session
    shield?.orderOut(nil)
    shield = nil
    columns.forEach {
      $0.panel.ignoresMouseEvents = true
      $0.bridge?.ignoresMouseEvents = true
    }
    let target = dest
    let activity = ProcessInfo.processInfo.beginActivity(
      options: .userInitiated, reason: "DeepDrop 文件操作")
    io.async {
      let results = urls.map { src in
        Result { try TransferReceipt(src, to: target, copy: op == .copy) }
      }
      DispatchQueue.main.async {
        defer { ProcessInfo.processInfo.endActivity(activity) }
        self.busy = false
        self.counts.invalidate()
        let good = results.compactMap { try? $0.get() }.filter(\.changed)
        let errors = results.compactMap { r -> String? in
          if case .failure(let e) = r { return e.localizedDescription }
          return nil
        }
        if self.session == token {
          if let first = good.first, let depth = self.columns.lastIndex(where: { $0.folder.path == target.path }) {
            self.trim(depth + 1)
            let c = self.columns[depth]
            c.highlight(nil)
            c.confirm(
              first.output,
              name: good.count == 1 ? first.output.lastPathComponent : "\(good.count) 个项目")
          }
        }
        if let reason = errors.first {
          let a = NSAlert()
          a.messageText = "\(errors.count) 个项目未能放入「\(target.lastPathComponent)」"
          a.informativeText = reason
          NSApp.activate(ignoringOtherApps: true)
          a.runModal()
        }
        guard self.session == token else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.38) {
          guard self.session == token else { return }
          self.clear()
          self.presentReceipt(good, target: target, near: p)
        }
      }
    }
    return true
  }

  func presentReceipt(_ good: [TransferReceipt], target: URL, near point: CGPoint) {
    guard let first = good.first else { return }
    notice.show(
      DropNotice.message(for: target, copy: first.copy, count: good.count), near: point,
      undo: { [weak self] in self?.undo(good, near: point) },
      reveal: { NSWorkspace.shared.activateFileViewerSelecting(good.map(\.output)) })
  }

  private func undo(_ receipts: [TransferReceipt], near point: CGPoint) {
    guard !busy else { return }
    busy = true
    io.async {
      let failures = receipts.reversed().compactMap { item -> String? in
        do {
          try item.undo()
          return nil
        } catch { return item.output.lastPathComponent + "・" + error.localizedDescription }
      }
      DispatchQueue.main.async {
        self.busy = false
        self.counts.invalidate()
        if let reason = failures.first {
          let alert = NSAlert()
          alert.messageText = "\(failures.count) 个项目未能撤销"
          alert.informativeText = reason
          NSApp.activate(ignoringOtherApps: true)
          alert.runModal()
        } else {
          self.notice.show(receipts.first?.copy == true ? "已撤销复制，副本已移到废纸篓" : "已移回原位置", near: point)
        }
      }
    }
  }
}
