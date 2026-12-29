import AppKit

// Offline product shot. All coordinates refer to a 1440 x 900 desktop.
let app = NSApplication.shared
app.setActivationPolicy(.prohibited)
let size = 1080
let ctx = CGContext(
  data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4,
  space: CGColorSpace(name: CGColorSpace.sRGB)!,
  bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
)!
NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
let menu = MenuController()
menu.demo = true
let desktop = CGRect(x: 0, y: 0, width: 1440, height: 900)
let folder = CGRect(x: 1344, y: 784, width: 64, height: 60)
let names = ["Projects", "Lumen Studio", "2026", "Proposals"]
let contents = [
  ["Arcadia", "Fieldwork", "Kite Labs", "Lumen Studio", "Northwind", "Orbit", "Pacific"],
  ["2025", "2026", "Brand assets", "Photography", "Research"],
  ["Briefs", "Invoices", "Proposals", "Receipts"],
  ["Spring.pdf", "Winter.pdf"],
]
let selection = [3, 1, 2]
var anchor = folder
for (i, name) in names.enumerated() {
  let list = contents[i].map { Entry(name: $0, folder: i < 3, date: Date()) }
  let c = Column(
    URL(fileURLWithPath: "/" + name), list, anchor: anchor, leftward: true, screen: desktop,
    manager: menu)
  let totals = [[8, 11, 4, 13, 6, 9, 0], [5, 7, 1, 0, 0], [0, 4, 2, 1], []]
  c.counts = Dictionary(uniqueKeysWithValues: zip(contents[i], totals[i]))
  menu.columns.append(c)
  if i < 3 { anchor = c.panel.convertToScreen(c.rowRect(selection[i]).insetBy(dx: -4, dy: 0)) }
}
let dock = [
  "Messages", "Mail", "Maps", "Photos", "FaceTime", "Calendar", "Notes", "Music", "System Settings",
].map {
  NSWorkspace.shared.icon(forFile: "/System/Applications/" + $0 + ".app")
}
let cursor = NSCursor.arrow
let page = NSWorkspace.shared.icon(for: .pdf)
func color(_ hex: Int, _ alpha: CGFloat = 1) -> NSColor {
  NSColor(
    srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat((hex >> 8) & 255) / 255,
    blue: CGFloat(hex & 255) / 255, alpha: alpha)
}
func pill(_ rect: CGRect, _ radius: CGFloat, _ fill: NSColor) {
  fill.setFill()
  NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
}
func label(_ text: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat = 13) {
  (text as NSString).draw(
    at: CGPoint(x: x, y: y),
    withAttributes: [
      .font: NSFont.systemFont(ofSize: size, weight: .medium), .foregroundColor: NSColor.white,
    ])
}
func wallpaper() {
  NSGradient(colors: [color(0xC5274E), color(0xFF6336), color(0xFFBC34), color(0xFFE08A)])!.draw(
    in: desktop, angle: 118)
  let wave = NSBezierPath()
  wave.move(to: CGPoint(x: -10, y: 760))
  wave.curve(
    to: CGPoint(x: 1460, y: 580), controlPoint1: CGPoint(x: 420, y: -620),
    controlPoint2: CGPoint(x: 910, y: 1130))
  wave.line(to: CGPoint(x: 1460, y: -10))
  wave.line(to: CGPoint(x: -10, y: -10))
  wave.close()
  NSGradient(colors: [color(0x772266), color(0xE63954), color(0xFF8C34), color(0xFFDD73)])!.draw(
    in: wave, angle: 72)
  let blue = NSBezierPath()
  blue.move(to: CGPoint(x: 550, y: 920))
  blue.curve(
    to: CGPoint(x: 1460, y: 220), controlPoint1: CGPoint(x: 1230, y: 867),
    controlPoint2: CGPoint(x: 1060, y: 138))
  blue.line(to: CGPoint(x: 1460, y: 920))
  blue.close()
  NSGradient(colors: [color(0x98F2EE), color(0x2187CF), color(0x34348C)])!.draw(in: blue, angle: 33)
}
let frost: CGImage = {
  let bitmap = CGContext(
    data: nil, width: 1440, height: 900, bitsPerComponent: 8, bytesPerRow: 0,
    space: CGColorSpace(name: CGColorSpace.sRGB)!,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = NSGraphicsContext(cgContext: bitmap, flipped: false)
  wallpaper()
  NSGraphicsContext.restoreGraphicsState()
  let texture = CIImage(cgImage: bitmap.makeImage()!).clampedToExtent().applyingGaussianBlur(
    sigma: 22)
  return CIContext().createCGImage(texture, from: desktop)!
}()
func ease(_ t: Double, _ a: Double, _ b: Double) -> Double {
  let u = max(0, min(1, (t - a) / (b - a)))
  return u * u * u * (10 + u * (-15 + 6 * u))
}
func sample(_ t: Double, _ keys: [(Double, Double, Double)]) -> CGPoint {
  var point = CGPoint(x: keys[0].1, y: keys[0].2)
  for i in 1..<keys.count {
    let a = keys[i - 1]
    let b = keys[i]
    let p = ease(t, a.0, b.0)
    point.x += (b.1 - a.1) * p
    point.y += (b.2 - a.2) * p
  }
  return point
}
let starts = [2.7, 4.1, 5.48, 6.88]
func frame(_ t: Double) {
  ctx.saveGState()
  NSGradient(starting: color(0xCDD0D5), ending: color(0xF7F8FA))!.draw(
    in: CGRect(x: 0, y: 0, width: size, height: size), angle: 90)
  let zoom = ease(t, 0.65, 2.05) - ease(t, 10.0, 11.7)
  let scale = 0.69 + zoom * 1.27
  let camera = sample(
    t,
    [
      (0.65, 720, 450), (2.05, 1186, 665), (3.15, 1186, 665), (4.48, 1080, 665), (5.98, 838, 641),
      (7.65, 592, 617), (10.0, 592, 617), (11.7, 720, 450),
    ])
  ctx.translateBy(x: 540, y: 540)
  ctx.scaleBy(x: scale, y: scale)
  ctx.translateBy(x: -camera.x, y: -camera.y)
  ctx.saveGState()
  ctx.setShadow(
    offset: CGSize(width: 0, height: -22 * scale), blur: 36 * scale,
    color: color(0x10101A, 0.44).cgColor)
  pill(desktop.insetBy(dx: -10, dy: -10), 28, .black)
  ctx.restoreGState()
  NSBezierPath(roundedRect: desktop, xRadius: 19, yRadius: 19).addClip()
  wallpaper()
  pill(CGRect(x: 0, y: 872, width: 1440, height: 28), 0, color(0x14365B, 0.14))
  pill(CGRect(x: 636, y: 871, width: 168, height: 48), 10, .black)
  label("    Finder     File     Edit     View     Go     Window     Help", 22, 878)
  label("DeepDrop", 1136, 878)
  for (index, name) in ["battery.100", "wifi", "magnifyingglass"].enumerated() {
    let icon = NSImage(systemSymbolName: name, accessibilityDescription: nil)!
    let r = CGRect(x: 1214 + index * 29, y: 879, width: 20, height: 14)
    ctx.saveGState()
    ctx.beginTransparencyLayer(auxiliaryInfo: nil)
    icon.draw(in: r)
    ctx.setBlendMode(.sourceIn)
    ctx.setFillColor(NSColor.white.cgColor)
    ctx.fill(r)
    ctx.endTransparencyLayer()
    ctx.restoreGState()
  }
  label("Mon 28 Dec   09:41", 1303, 878)
  pill(CGRect(x: 452, y: 10, width: 536, height: 65), 20, color(0xffffff, 0.32))
  for (i, icon) in dock.enumerated() {
    icon.draw(in: CGRect(x: 460 + i * 58, y: 14, width: 56, height: 56))
  }
  if t > 2.55 && t < 8.24 { pill(folder.insetBy(dx: -4, dy: -4), 12, color(0x093152, 0.42)) }
  SmallIcon.dragFolder.draw(in: folder)
  label("Projects", 1351, 766)
  if t < 8.24 {
    ctx.saveGState()
    if t > 2.12 { ctx.setAlpha(0.42) }
    page.draw(in: CGRect(x: 1348, y: 663, width: 56, height: 56))
    if t > 1.95 { pill(CGRect(x: 1330, y: 640, width: 92, height: 20), 5, .systemBlue) }
    label("Summer.pdf", 1337, 642)
    ctx.restoreGState()
  }
  let mouse = sample(
    t,
    [
      (0.65, 890, 415), (1.94, 1375, 689), (2.12, 1375, 689), (2.58, 1374, 815), (3.12, 1374, 815),
      (3.93, 1220, 730), (4.52, 1220, 730), (5.32, 991, 702), (5.92, 991, 702), (6.72, 750, 646),
      (7.35, 750, 646), (8.04, 489, 646), (8.5, 489, 646), (9.15, 545, 683),
    ])
  if t >= 2.7 && t < 8.98 {
    var boxes: [CGRect] = []
    var bridges: [CGRect] = []
    let active = starts.filter { t >= $0 }.count
    let insert = ease(t, 7.72, 7.94)
    let leaf = menu.columns.last!
    if insert > 0 && !leaf.inserted {
      leaf.inserted = true
      var expanded = leaf.panel.frame
      expanded.size.height += rh
      expanded.origin.y -= rh
      leaf.panel.setFrame(expanded, display: false)
      leaf.canvas.frame = leaf.panel.contentView!.bounds
    }
    for i in 0..<active {
      let c = menu.columns[i]
      var box = c.panel.frame
      if i == 3 && insert > 0 {
        box.origin.y += rh * (1 - insert)
        box.size.height -= rh * (1 - insert)
      }
      boxes.append(
        LiquidGlass.reveal(
          box, left: true, originY: c.anchorY, time: t - starts[i], attached: c.bridge != nil))
      if let b = c.bridge { bridges.append(b.frame) }
    }
    let path = LiquidGlass.outline(
      [folder] + boxes, bridges: bridges,
      progress: min(1, (t - starts[active - 1]) / Config.menuAppearDuration))
    ctx.saveGState()
    ctx.setAlpha(1 - ease(t, 8.65, 8.98))
    ctx.beginTransparencyLayer(auxiliaryInfo: nil)
    ctx.saveGState()
    ctx.setShadow(
      offset: CGSize(width: 0, height: -6 * scale), blur: 17 * scale,
      color: color(0x341207, 0.55).cgColor)
    ctx.addPath(path)
    ctx.setFillColor(color(0x100E1B, 0.54).cgColor)
    ctx.fillPath()
    ctx.restoreGState()
    ctx.addPath(path)
    ctx.clip()
    ctx.draw(frost, in: desktop)
    ctx.setFillColor(color(0x140F18, 0.60).cgColor)
    ctx.fill(desktop)
    for (w, a) in [(10.0, 0.08), (1.8, 0.56)] {
      ctx.addPath(path)
      ctx.setLineWidth(w)
      ctx.setStrokeColor(color(0xffffff, a).cgColor)
      ctx.strokePath()
    }
    SmallIcon.dragFolder.draw(in: folder.insetBy(dx: 5, dy: 5))
    for i in 0..<active {
      let c = menu.columns[i]
      let box = c.panel.frame
      ctx.saveGState()
      ctx.clip(to: boxes[i])
      ctx.translateBy(x: box.minX, y: box.minY)
      ctx.setAlpha(min(1, max(0, ((t - starts[i]) / Config.menuAppearDuration - 0.13) * 1.8)))
      if i < 3 {
        if t > starts[i + 1] - 0.16 { c.selected = selection[i] }
        c.dimmed = i < 2 && t > starts[i + 2] - 0.16
      } else if insert > 0 {
        if t >= 8.24 { c.canvas.confirmation = "Summer.pdf" }

      }
      c.canvas.draw(c.canvas.bounds.insetBy(dx: -40, dy: -40))
      ctx.restoreGState()
    }
    ctx.endTransparencyLayer()
    ctx.restoreGState()
  }
  if t >= 8.9 && t < 8.9 + DropNotice.duration {
    ctx.saveGState()
    ctx.setAlpha(ease(t, 8.9, 9.1) * (1 - ease(t, 12.7, 12.9)))
    ctx.beginTransparencyLayer(auxiliaryInfo: nil)
    let box = CGRect(x: 340, y: 592, width: 504, height: 40)
    ctx.saveGState()
    ctx.setShadow(
      offset: CGSize(width: 0, height: -6 * scale), blur: 15 * scale,
      color: color(0x341207, 0.35).cgColor)
    pill(box, 14, color(0x160E15, 0.54))
    ctx.restoreGState()
    NSColor.white.withAlphaComponent(0.45).setStroke()
    NSBezierPath(roundedRect: box, xRadius: 14, yRadius: 14).stroke()
    label("✓   已移到 Projects › Lumen Studio › 2026 › Proposals", 354, 605, 11.2)
    pill(CGRect(x: 659, y: 600, width: 46, height: 24), 7, color(0xffffff, 0.16))
    label("撤销", 670, 605, 12)
    pill(CGRect(x: 713, y: 600, width: 92, height: 24), 7, color(0xffffff, 0.16))
    label("在访达中显示", 723, 605, 12)
    label("×", 819, 603, 14)
    ctx.endTransparencyLayer()
    ctx.restoreGState()
  }
  if t >= 2.12 && t < 8.24 {
    page.draw(
      in: CGRect(x: mouse.x + 8, y: mouse.y - 35, width: 30, height: 30), from: .zero,
      operation: .sourceOver, fraction: 0.88)
  }
  let icon = cursor.image
  icon.draw(
    at: CGPoint(x: mouse.x - cursor.hotSpot.x, y: mouse.y - icon.size.height + cursor.hotSpot.y),
    from: .zero, operation: .sourceOver, fraction: 1)
  ctx.restoreGState()
  FileHandle.standardOutput.write(
    Data(bytesNoCopy: ctx.data!, count: size * size * 4, deallocator: .none))
}
for i in 0..<816 { autoreleasepool { frame(Double(i) / 60) } }
