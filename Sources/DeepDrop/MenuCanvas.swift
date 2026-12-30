import AppKit

// Never ask IconServices for a full document icon. Each shared drawing is
// rasterized only at the size shown (16 pt, or 28 pt for the drag image).
enum SmallIcon {
  static let folder = make(folder: true, side: 16)
  static let file = make(folder: false, side: 16)
  static let dragFile = make(folder: false, side: 28)
  static let dragFolder = make(folder: true, side: 28)

  private static func make(folder: Bool, side: CGFloat) -> NSImage {
    NSImage(size: NSSize(width: side, height: side), flipped: false) { box in
      guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
      ctx.saveGState()
      defer { ctx.restoreGState() }
      ctx.scaleBy(x: box.width / 16, y: box.height / 16)
      func rounded(
        _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat, _ color: NSColor
      ) {
        color.setFill()
        NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: r, yRadius: r)
          .fill()
      }
      if folder {
        let back = NSColor(srgbRed: 0.20, green: 0.65, blue: 0.92, alpha: 1)
        rounded(0.5, 8, 6.5, 6.5, 1.4, back)
        rounded(0.5, 3, 15, 10, 1.5, back)
        rounded(1.2, 7, 13.6, 5, 1, .white)
        let face = NSBezierPath(
          roundedRect: NSRect(x: 0.5, y: 2, width: 15, height: 9.5), xRadius: 1.5, yRadius: 1.5)
        NSGradient(
          starting: NSColor(srgbRed: 0.21, green: 0.68, blue: 0.95, alpha: 1),
          ending: NSColor(srgbRed: 0.54, green: 0.86, blue: 1, alpha: 1))?.draw(in: face, angle: 90)
      } else {
        let page = NSBezierPath()
        page.move(to: NSPoint(x: 3, y: 1))
        for (x, y) in [(13, 1), (13, 11), (9, 15), (3, 15)] { page.line(to: NSPoint(x: x, y: y)) }
        page.close()
        NSColor.white.setFill()
        page.fill()
        let fold = NSBezierPath()
        fold.move(to: NSPoint(x: 9, y: 15))
        fold.line(to: NSPoint(x: 9, y: 11))
        fold.line(to: NSPoint(x: 13, y: 11))
        fold.close()
        NSColor(white: 0.80, alpha: 1).setFill()
        fold.fill()
        for y: CGFloat in [5, 7, 9] { rounded(5, y, 6, 0.7, 0.3, NSColor(white: 0.68, alpha: 1)) }
      }
      return true
    }
  }
}

// One drawing surface per column. It owns neither directory entries nor the panel.
final class MenuCanvas: NSView {
  weak var column: Column?
  var confirmation: String?
  private static let months = "Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec".split(
    separator: " ")
  private static let paragraph: NSParagraphStyle = {
    let p = NSMutableParagraphStyle()
    p.lineBreakMode = .byTruncatingTail
    return p
  }()
  private static func date(_ date: Date) -> String {
    let cal = Calendar(identifier: .gregorian)
    if cal.isDateInToday(date) { return "Today" }
    if cal.isDateInYesterday(date) { return "Yesterday" }
    let d = cal.dateComponents([.day, .month], from: date)
    guard let day = d.day, let m = d.month, (1...12).contains(m) else { return "" }
    return "\(day) \(months[m-1])"
  }
  override func draw(_ dirtyRect: NSRect) {
    guard let c = column else { return }
    let top = bounds.maxY - 21
    SmallIcon.folder.draw(in: CGRect(x: 12, y: top, width: 15, height: 15))
    (c.folder.lastPathComponent as NSString).draw(
      in: CGRect(x: 34, y: top - 1, width: bounds.width - (c.leaf ? 46 : 140), height: 17),
      withAttributes: [
        .font: NSFont.systemFont(ofSize: 12, weight: .medium),
        .foregroundColor: NSColor.white.withAlphaComponent(0.68), .paragraphStyle: Self.paragraph,
      ])
    if !c.leaf && c.query.isEmpty && c.searchPanel?.field.currentEditor()?.string.isEmpty != false {
      let hint = "输入查找" as NSString
      let attr: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 11),
        .foregroundColor: NSColor.white.withAlphaComponent(0.58),
      ]
      hint.draw(
        at: CGPoint(x: bounds.maxX - 14 - hint.size(withAttributes: attr).width, y: top),
        withAttributes: attr)
    }
    if c.unavailable {
      let message = (c.filteringMessage) as NSString
      let attr: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 12),
        .foregroundColor: NSColor.white.withAlphaComponent(0.75),
      ]
      message.draw(
        at: CGPoint(
          x: bounds.midX - message.size(withAttributes: attr).width / 2, y: c.rowRect(0).midY - 8),
        withAttributes: attr)
      return
    }
    let extra = c.extraRows
    for slot in 0..<max(1, c.count + extra) {
      let r = c.rowRect(slot)
      guard dirtyRect.intersects(r) else { continue }
      let index = c.offset + slot - extra
      let first = slot == 0 && (extra == 1 || c.count == 0)
      let path = NSBezierPath(roundedRect: r.insetBy(dx: 0.75, dy: 0.75), xRadius: 6, yRadius: 6)
      if first && confirmation == nil {
        if c.preview && c.count == 0 {
          let text = "空文件夹" as NSString
          let attr: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 13), .foregroundColor: NSColor.lightGray,
          ]
          text.draw(
            at: NSPoint(x: r.midX - text.size(withAttributes: attr).width / 2, y: r.midY - 8),
            withAttributes: attr)
        } else {
          NSColor.systemBlue.setStroke()
          path.lineWidth = 1.5
          path.stroke()
          if !c.leaf {
            let text = (c.preview ? "打开此文件夹" : "放入此文件夹") as NSString
            let attr: [NSAttributedString.Key: Any] = [
              .font: NSFont.systemFont(ofSize: 12, weight: .medium),
              .foregroundColor: NSColor.white.withAlphaComponent(0.9),
            ]
            text.draw(at: CGPoint(x: r.midX - text.size(withAttributes: attr).width / 2,
                                  y: r.midY - 8), withAttributes: attr)
          }
        }
        continue
      }
      let folder = !first && c.entries[index].folder
      let selected = first || index == c.selected
      if selected {
        ((c.dimmed && !first) ? NSColor.white.withAlphaComponent(0.14) : NSColor.systemBlue)
          .setFill()
        path.fill()
      }
      let image = folder ? SmallIcon.folder : SmallIcon.file
      image.draw(in: NSRect(x: r.minX + 8, y: r.midY - 8, width: 16, height: 16))
      let trailing: NSString =
        (folder ? "›" : first ? "Now" : Self.date(c.entries[index].date)) as NSString
      let secondary: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: folder ? 16 : 11),
        .foregroundColor: NSColor.white.withAlphaComponent(selected ? 0.92 : 0.62),
      ]
      let size = trailing.size(withAttributes: secondary)
      var right = r.maxX - 10 - size.width
      trailing.draw(
        at: NSPoint(x: right, y: round(r.midY - size.height / 2)), withAttributes: secondary)
      if folder, let value = c.counts[c.entries[index].name], value > 0 {
        let label = String(value) as NSString
        let attr: [NSAttributedString.Key: Any] = [
          .font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .medium),
          .foregroundColor: NSColor.white.withAlphaComponent(selected ? 0.97 : 0.74),
        ]
        let sz = label.size(withAttributes: attr)
        let w = max(19, ceil(sz.width) + 11)
        right -= w + 8
        let capsule = CGRect(x: right, y: r.midY - 8, width: w, height: 16)
        NSColor.white.withAlphaComponent(selected ? 0.19 : 0.11).setFill()
        NSBezierPath(roundedRect: capsule, xRadius: 8, yRadius: 8).fill()
        label.draw(
          at: CGPoint(x: capsule.midX - sz.width / 2, y: round(r.midY - sz.height / 2)),
          withAttributes: attr)
      }
      let name = (first ? (confirmation ?? "") : c.entries[index].name) as NSString
      let x = r.minX + 30
      name.draw(
        in: NSRect(x: x, y: r.midY - 8, width: max(1, right - x - 7), height: 17),
        withAttributes: [
          .font: NSFont.systemFont(ofSize: Config.fontSize),
          .foregroundColor: NSColor.white.withAlphaComponent(selected ? 1 : 0.92),
          .paragraphStyle: Self.paragraph,
        ])
    }
  }
}
