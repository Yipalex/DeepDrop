import Cocoa

func trace(_ message: @autoclosure () -> String) {
  if CommandLine.arguments.contains("--verbose") { NSLog("%@", message()) }
}
final class MenuController {
  var active = false
  var files = [URL]()
  var columns = [Column]()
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
  var lastScroll = Date()
  var crossVolume = false
  var busy = false
  var demo = false
  var browsing = false
  var pressed = false
  func browseTarget(at p: CGPoint) -> URL? {
    guard active, browsing else { return nil }
    if let c = columns.last(where: { $0.panel.frame.contains(p) }) {
      return c.index(p).map { c.entries[$0].url(in: c.folder) } ?? c.folder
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
    active = true
    files = urls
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
    for (i, c) in columns.dropFirst(n).reversed().enumerated() {
      c.hide(Double(i) * Config.dismissStagger)
    }
    columns.removeLast(columns.count - n)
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
    let overlay = floating(frame, manager: self, glass: false)
    shield = overlay
    overlay.orderFrontRegardless()
    let bounds = screen.visibleFrame.insetBy(dx: 4, dy: 4)
    load(url, anchor: frame, left: frame.midX > bounds.midX, screen: bounds, depth: 0)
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
      }
    }
  }
  func inside(_ p: CGPoint) -> Bool {
    shield?.frame.contains(p) == true || columns.contains { $0.panel.frame.contains(p) }
  }
  func track(_ p: CGPoint) {
    guard active else { return }
    guard let k = columns.lastIndex(where: { $0.panel.frame.contains(p) }) else {
      if shield?.frame.contains(p) == true {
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
    guard !c.leaf else {
      if !browsing { c.insert() }
      return
    }
    let f = c.panel.frame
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
    let step = p.y > f.maxY - 10 ? -1 : (p.y < f.minY + 10 ? 1 : 0)
    if step != 0, c.offset + step >= 0, c.offset + step + c.count <= c.entries.count,
      Date().timeIntervalSince(lastScroll) > 0.12
    {
      lastScroll = Date()
      c.offset += step
      c.selected = nil
      c.rebuild()
    }
    guard let i = c.index(p) else { return }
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
    DispatchQueue.main.asyncAfter(deadline: .now() + Config.submenuDwellDelay) { [weak self] in
      guard let self, self.active, self.serial == token else { return }
      let anchor = c.panel.convertToScreen(c.rowRect(i - c.offset).insetBy(dx: -4, dy: 0))
      self.load(
        c.entries[i].url(in: c.folder), anchor: anchor, left: c.left, screen: c.screen, depth: k + 1
      )
    }
  }
  func operation(_ sender: NSDraggingInfo) -> NSDragOperation {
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
    if let c = columns.last(where: { $0.panel.frame.contains(p) }) {
      dest = c.index(p).map { c.entries[$0].url(in: c.folder) } ?? c.folder
    }
    trace("drop \(dest.lastPathComponent) op=\(op.rawValue)")
    active = false
    busy = true
    serial += 1
    let token = session
    shield?.orderOut(nil)
    shield = nil
    columns.forEach { $0.panel.ignoresMouseEvents = true }
    let target = dest
    let activity = ProcessInfo.processInfo.beginActivity(
      options: .userInitiated, reason: "DeepDrop 文件操作")
    io.async {
      let results = urls.map { src in Result { try transfer(src, to: target, copy: op == .copy) } }
      DispatchQueue.main.async {
        defer { ProcessInfo.processInfo.endActivity(activity) }
        self.busy = false
        let good = results.compactMap { try? $0.get() }
        let errors = results.compactMap { r -> String? in
          if case .failure(let e) = r { return e.localizedDescription }
          return nil
        }
        if self.session == token {
          if let first = good.first, let c = self.columns.last, c.folder.path == target.path {
            c.confirm(first, name: good.count == 1 ? first.lastPathComponent : "\(good.count) 个项目")
          }
          DispatchQueue.main.asyncAfter(deadline: .now() + 0.85) {
            if self.session == token { self.clear() }
          }
        }
        if let reason = errors.first {
          let a = NSAlert()
          a.messageText = "\(errors.count) 个项目未能放入「\(target.lastPathComponent)」"
          a.informativeText = reason
          NSApp.activate(ignoringOtherApps: true)
          a.runModal()
        }
      }
    }
    return true
  }
}
