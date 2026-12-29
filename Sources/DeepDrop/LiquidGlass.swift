import AppKit

/// Coordinates are in screen points, with the origin at bottom left.
enum LiquidGlass {
  // NSVisualEffectView only consumes the alpha channel. Keep native pixel density.
  static func mask(_ path: CGPath, size: CGSize, scale: CGFloat) -> NSImage {
    if let context = CGContext(data: nil, width: Int(ceil(size.width * scale)),
      height: Int(ceil(size.height * scale)), bitsPerComponent: 8, bytesPerRow: 0,
      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue) {
      context.scaleBy(x: scale, y: scale)
      context.setFillColor(gray: 1, alpha: 1)
      context.addPath(path)
      context.fillPath()
      if let alpha = context.makeImage() {
        return NSImage(cgImage: alpha, size: size)
      }
    }
    return NSImage(size: size, flipped: false) { _ in
      guard let context = NSGraphicsContext.current?.cgContext else { return false }
      context.addPath(path)
      context.setFillColor(NSColor.white.cgColor)
      context.fillPath()
      return true
    }
  }

  static let gap: CGFloat = 14
  static let header: CGFloat = 28

  static func origin(_ frame: CGRect, screen: CGRect) -> CGRect {
    let size = min(76, max(40, max(frame.height, min(64, frame.width))))
    return CGRect(
      x: max(screen.minX, min(screen.maxX - size, frame.midX - size / 2)),
      y: max(screen.minY, min(screen.maxY - size, frame.midY - size / 2)), width: size, height: size
    ).integral
  }

  static func layout(anchor: CGRect, size: CGSize, screen: CGRect, preferLeft: Bool, child: Bool)
    -> (box: CGRect, left: Bool, bridge: CGRect?)
  {
    let space = child ? gap : 0
    let fitsLeft = anchor.minX - size.width - space >= screen.minX
    let fitsRight = anchor.maxX + size.width + space <= screen.maxX
    let left = preferLeft ? fitsLeft || !fitsRight : !fitsRight && fitsLeft
    let x = left ? anchor.minX - size.width - space : anchor.maxX + space
    let top = anchor.midY + header + rh / 2 + 5
    let box = CGRect(
      x: max(screen.minX, min(x, screen.maxX - size.width)),
      y: max(screen.minY, min(top - size.height, screen.maxY - size.height)),
      width: size.width, height: size.height)
    guard child, abs(box.minX - x) < 0.01 else { return (box, left, nil) }
    return (
      box, left,
      CGRect(
        x: left ? box.maxX : anchor.maxX, y: anchor.midY - rh / 2,
        width: gap, height: rh)
    )
  }

  // The sides start tangent to the panels and meet at a narrow waist.
  static func neck(_ r: CGRect, progress: CGFloat, boxes: [CGRect]) -> CGPath {
    let p = CGMutablePath()
    let a = r.minX
    let b = r.maxX
    let y = r.midY
    let waist = 6 + 3 * progress
    let shoulder = waist + 9
    // At the last row the seam meets a rounded corner. End inside the
    // circle instead of leaving a thin vertical spur outside the mask.
    func end(_ x: CGFloat, _ direction: CGFloat, _ sign: CGFloat) -> CGPoint {
      let corner = boxes.contains { box in
        let edge = direction < 0 ? box.maxX : box.minX
        return abs(edge - x) < 0.5 && (sign > 0 ? box.maxY - y : y - box.minY) < shoulder + 10
      }
      return CGPoint(
        x: x + (corner ? direction * 5 : 0), y: y + sign * (corner ? waist + 4 : shoulder))
    }
    let upperLeft = end(a, -1, 1)
    let upperRight = end(b, 1, 1)
    let lowerLeft = end(a, -1, -1)
    let lowerRight = end(b, 1, -1)
    p.move(to: upperLeft)
    p.addCurve(
      to: upperRight, control1: CGPoint(x: a, y: y + waist - 3),
      control2: CGPoint(x: b, y: y + waist - 3))
    p.addLine(to: lowerRight)
    p.addCurve(
      to: lowerLeft, control1: CGPoint(x: b, y: y - waist + 3),
      control2: CGPoint(x: a, y: y - waist + 3))
    p.closeSubpath()
    return p
  }

  static let pull: CGFloat = 0.16
  static func reveal(
    _ box: CGRect, left: Bool, originY: CGFloat, time: Double, attached: Bool = false
  ) -> CGRect {
    let delay = attached ? pull : 0
    let t = max(0, min(1, (time / Config.menuAppearDuration - delay) / (1 - delay)))
    let k = 1 - pow(1 - t, 3) * cos(2.4 * t)
    let width = box.width * k
    let h = min(36, box.height)
    let y = min(box.maxY - h, max(box.minY, originY - h / 2))
    return CGRect(
      x: left ? box.maxX - width : box.minX, y: y + (box.minY - y) * k,
      width: width, height: h + (box.height - h) * k)
  }

  static func outline(_ boxes: [CGRect], bridges: [CGRect], progress: CGFloat,
    prefix: CGPath? = nil) -> CGPath {
    var path: CGPath = prefix ?? CGMutablePath()
    for box in boxes.suffix(prefix == nil ? boxes.count : 1) where box.width > 0 {
      let radius = min(15, box.width / 2, box.height / 2)
      path = path.union(
        CGPath(roundedRect: box, cornerWidth: radius, cornerHeight: radius, transform: nil))
    }
    for (index, bridge) in bridges.enumerated() {
      let newest = index == bridges.count - 1 && bridges.count == boxes.count - 1
      if prefix != nil && !newest { continue }
      if newest, progress < pull, let child = boxes.last {
        // Pull a rounded lip out of the selected row before revealing the child.
        let left = child.midX < bridge.midX
        let edge = left ? bridge.maxX : bridge.minX
        let tip = edge + (left ? -1 : 1) * gap * progress / pull
        let lip = CGMutablePath()
        lip.move(to: CGPoint(x: edge, y: bridge.midY - 16))
        lip.addCurve(
          to: CGPoint(x: tip, y: bridge.midY),
          control1: CGPoint(x: edge, y: bridge.midY - 8),
          control2: CGPoint(x: tip, y: bridge.midY - 10))
        lip.addCurve(
          to: CGPoint(x: edge, y: bridge.midY + 16),
          control1: CGPoint(x: tip, y: bridge.midY + 10),
          control2: CGPoint(x: edge, y: bridge.midY + 8))
        lip.closeSubpath()
        path = path.union(lip)
      } else {
        path = path.union(neck(bridge, progress: newest ? progress : 1, boxes: boxes))
      }
    }
    return path
  }
}

final class GlassBackdrop {
  private let window: NSPanel
  private let blur = NSVisualEffectView()
  private let rim = CAShapeLayer()
  private let bevel = CAShapeLayer()
  private var timer: Timer?

  init() {
    window = NSPanel(
      contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
      backing: .buffered, defer: false)
    window.level = .popUpMenu
    window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
    window.isOpaque = false
    window.backgroundColor = .clear
    window.hidesOnDeactivate = false
    window.ignoresMouseEvents = true
    window.animationBehavior = .none
    window.hasShadow = true
    window.contentView = blur
    blur.appearance = NSAppearance(named: .darkAqua)
    blur.material = .popover
    blur.blendingMode = .behindWindow
    blur.state = .active
    blur.wantsLayer = true
    for (layer, width, alpha) in [(bevel, CGFloat(9), CGFloat(0.07)), (rim, 1.8, 0.54)] {
      layer.fillColor = nil
      layer.lineWidth = width
      layer.strokeColor = NSColor.white.withAlphaComponent(alpha).cgColor
      blur.layer?.addSublayer(layer)
    }
  }

  func update(_ columns: [Column], opening: Bool) {
    timer?.invalidate()
    guard let first = columns.first, let last = columns.last else {
      window.orderOut(nil)
      return
    }
    let frame = columns.reduce(first.originBox ?? CGRect.null) { $0.union($1.panel.frame) }.insetBy(
      dx: -3, dy: -3)
    window.setFrame(frame, display: false)
    let boxes = ([first.originBox].compactMap { $0 } + columns.map { $0.panel.frame }).map {
      $0.offsetBy(dx: -frame.minX, dy: -frame.minY)
    }
    let bridges = columns.compactMap { $0.bridge?.frame.offsetBy(dx: -frame.minX, dy: -frame.minY) }
    // Only the newest panel and its neck change during an expansion.
    let prefix = boxes.count > 2 && bridges.count == boxes.count - 1
      ? LiquidGlass.outline(Array(boxes.dropLast()), bridges: Array(bridges.dropLast()), progress: 1)
      : nil
    let clip = CAShapeLayer()
    let start = CACurrentMediaTime()
    let animate = opening && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    func drawFrame(_ elapsed: Double) {
      var visible = boxes
      let box = boxes.last!
      let rect = LiquidGlass.reveal(
        box, left: last.left, originY: last.anchorY - frame.minY, time: elapsed,
        attached: last.bridge != nil)
      visible[visible.count - 1] = rect
      let progress = min(1, elapsed / Config.menuAppearDuration)
      let path = LiquidGlass.outline(visible, bridges: bridges, progress: progress, prefix: prefix)
      CATransaction.begin()
      CATransaction.setDisableActions(true)
      blur.maskImage = LiquidGlass.mask(path, size: frame.size, scale: window.backingScaleFactor)
      for layer in [rim, bevel] {
        layer.frame = blur.bounds
        layer.path = path
      }
      last.canvas.alphaValue = min(1, max(0, (progress - 0.13) * 1.8))
      if progress < 1 {
        clip.path = CGPath(rect: rect.offsetBy(dx: -box.minX, dy: -box.minY), transform: nil)
        last.canvas.layer?.mask = clip
      } else {
        last.canvas.layer?.mask = nil
      }
      CATransaction.commit()
      window.invalidateShadow()
    }
    for c in columns.dropLast() {
      c.canvas.alphaValue = 1
      c.canvas.layer?.mask = nil
    }
    drawFrame(animate ? 0.001 : Config.menuAppearDuration)
    window.order(
      .below, relativeTo: first.manager?.shield?.windowNumber ?? first.panel.windowNumber)
    guard animate else { return }
    let tick = Timer(timeInterval: 1 / 60, repeats: true) { timer in
      let elapsed = CACurrentMediaTime() - start
      drawFrame(elapsed)
      if elapsed >= Config.menuAppearDuration { timer.invalidate() }
    }
    timer = tick
    RunLoop.main.add(tick, forMode: .common)
  }

  func close() {
    timer?.invalidate()
    NSAnimationContext.runAnimationGroup(
      { context in
        context.duration = Config.dismissDuration
        window.animator().alphaValue = 0
      }, completionHandler: { [window] in window.orderOut(nil) })
  }
}
