import Cocoa

final class DragMonitor {
  let menu: MenuController
  let ax = DispatchQueue(label: "deepdrop.ax", qos: .userInitiated)
  var monitor: Any?
  var escape: Any?
  var timer: Timer?
  var baseline: Int?
  var finder: pid_t = 0
  var looking = false
  var candidate: URL?
  var since = Date()
  var previous = CGPoint.zero
  var lastCheck = Date.distantPast
  init(_ menu: MenuController) {
    self.menu = menu
    monitor = NSEvent.addGlobalMonitorForEvents(matching: [
      .leftMouseDown, .leftMouseDragged, .leftMouseUp, .flagsChanged,
    ]) { [weak self] e in
      guard let self else { return }
      switch e.type {
      case .flagsChanged:
        if e.modifierFlags.contains(.option) {
          guard !self.menu.busy, !self.menu.active, self.baseline == nil,
            NSEvent.pressedMouseButtons == 0
          else { return }
          self.start([], browsing: true)
        } else if self.menu.browsing && !self.menu.pressed {
          self.stop()
          self.menu.clear()
        }
      case .leftMouseDown:
        self.stop()
        if self.menu.busy { return }
        self.menu.clear()
        self.baseline = NSPasteboard(name: .drag).changeCount
      case .leftMouseDragged:
        guard let start = self.baseline, !self.menu.active else { return }
        let pb = NSPasteboard(name: .drag)
        guard start != pb.changeCount,
          let urls = pb.readObjects(
            forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
          !urls.isEmpty
        else { return }
        self.start(urls, browsing: false)
      case .leftMouseUp: self.stop()

      default: break
      }
    }
  }
  func start(_ urls: [URL], browsing: Bool) {
    if timer != nil { stop() }
    self.baseline = nil
    self.finder =
      NSRunningApplication.runningApplications(withBundleIdentifier: FinderAccess.id).first?
      .processIdentifier ?? 0
    guard self.finder != 0, FinderAccess.allowed() else { return }
    self.menu.begin(urls)
    self.menu.browsing = browsing
    self.lastCheck = .distantPast
    self.escape = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
      if event.keyCode == 53 {
        self?.stop()
        self?.menu.clear()
      }
    }
    let t = Timer(timeInterval: 1 / Double(Config.axPollHz), repeats: true) { [weak self] _ in
      self?.tick()
    }
    self.timer = t
    RunLoop.main.add(t, forMode: .common)
  }
  func stop() {
    if let escape {
      NSEvent.removeMonitor(escape)
      self.escape = nil
    }
    timer?.invalidate()
    timer = nil
    candidate = nil
    baseline = nil
    let token = menu.session
    if menu.active {
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { [menu] in
        if menu.session == token && menu.active { menu.clear() }
      }
    }
  }
  func tick() {
    if menu.browsing && menu.pressed && NSEvent.pressedMouseButtons & 1 == 0 {
      menu.release(at: NSEvent.mouseLocation)
    }
    if menu.browsing && !menu.pressed && !NSEvent.modifierFlags.contains(.option) {
      menu.clear()
    }
    guard menu.active, menu.browsing || NSEvent.pressedMouseButtons & 1 != 0 else {
      stop()
      return
    }
    let p = NSEvent.mouseLocation
    menu.track(p)
    if menu.inside(p) {
      candidate = nil
      return
    }
    if menu.browsing && menu.pressed { return }
    guard !looking, let top = NSScreen.screens.first?.frame.height else { return }
    if p == previous && candidate == nil && Date().timeIntervalSince(lastCheck) < 0.2 { return }
    previous = p
    lastCheck = Date()
    looking = true
    let token = menu.session
    ax.async { [finder] in
      let match = folderAt(p, top: top, finder: finder)
      DispatchQueue.main.async {
        self.looking = false
        guard self.menu.active, self.menu.session == token else { return }
        guard let (url, rect) = match, rect.insetBy(dx: -3, dy: -3).contains(NSEvent.mouseLocation),
          !self.menu.files.contains(where: { $0.path == url.path })
        else {
          self.candidate = nil
          return
        }
        if self.candidate != url {
          self.candidate = url
          self.since = Date()
        }
        if Date().timeIntervalSince(self.since) >= Config.originHoverDelay {
          self.menu.open(url, at: rect)
        }
      }
    }
  }
}
