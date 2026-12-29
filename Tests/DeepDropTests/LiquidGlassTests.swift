import AppKit
import XCTest

@testable import DeepDrop

final class LiquidGlassTests: XCTestCase {
  let screen = CGRect(x: -600, y: 500, width: 1200, height: 800)
  let size = CGSize(width: 224, height: 178)

  func testContinuousNeckInBothDirections() throws {
    let anchor = CGRect(x: -112, y: 850, width: 224, height: 28)
    for left in [true, false] {
      let placement = LiquidGlass.layout(
        anchor: anchor, size: size, screen: screen,
        preferLeft: left, child: true)
      let bridge = try XCTUnwrap(placement.bridge)
      XCTAssertEqual(placement.left, left)
      XCTAssertEqual(bridge.midY, anchor.midY)
      XCTAssertEqual(bridge.minX, left ? placement.box.maxX : anchor.maxX)
      XCTAssertEqual(bridge.maxX, left ? anchor.minX : placement.box.minX)
      let path = LiquidGlass.outline(
        [anchor.insetBy(dx: 0, dy: -60), placement.box],
        bridges: [bridge], progress: 1)
      for x in stride(from: bridge.minX - 5, through: bridge.maxX + 5, by: 0.5) {
        XCTAssertTrue(path.contains(CGPoint(x: x, y: anchor.midY)))
      }
      XCTAssertFalse(path.contains(CGPoint(x: bridge.midX, y: anchor.midY + 13)))
    }
  }

  func testFlipsAndClampsAtScreenBoundary() {
    let anchor = CGRect(x: -594, y: 505, width: 224, height: 28)
    let layout = LiquidGlass.layout(
      anchor: anchor, size: size, screen: screen, preferLeft: true, child: true)
    XCTAssertFalse(layout.left)
    XCTAssertTrue(screen.contains(layout.box))
    XCTAssertEqual(layout.box.minY, screen.minY)
    XCTAssertEqual(layout.bridge?.midY, anchor.midY)
  }

  func testExpansionStaysAttached() {
    let box = CGRect(origin: .zero, size: size)
    for left in [true, false] {
      let early = LiquidGlass.reveal(box, left: left, originY: 90, time: 0.03)
      XCTAssertLessThan(early.width, box.width)
      XCTAssertEqual(left ? early.maxX : early.minX, left ? box.maxX : box.minX)
      XCTAssertTrue(early.minY < 90 && early.maxY > 90)
      XCTAssertEqual(LiquidGlass.reveal(box, left: left, originY: 90, time: 0.5), box)
    }
  }

  func testBridgeTargetsChildFolderAndHeaderDoesNotSelectFirstRow() throws {
    _ = NSApplication.shared
    let manager = MenuController()
    manager.begin([])
    manager.browsing = true
    let entry = Entry(name: "Design", folder: true, date: Date())
    let root = URL(fileURLWithPath: "/Projects", isDirectory: true)
    let parent = Column(
      root, [entry], anchor: CGRect(x: 380, y: 850, width: 60, height: 60),
      leftward: true, screen: screen, manager: manager)
    manager.columns.append(parent)
    let row = parent.panel.convertToScreen(parent.rowRect(0).insetBy(dx: -4, dy: 0))
    let folder = entry.url(in: root)
    let child = Column(
      folder, [entry], anchor: row, leftward: true, screen: screen, manager: manager)
    manager.columns.append(child)
    let bridge = try XCTUnwrap(child.bridge?.frame)
    let crossing = CGPoint(x: bridge.midX, y: bridge.midY)
    manager.track(crossing)
    XCTAssertTrue(manager.inside(crossing))
    XCTAssertEqual(manager.browseTarget(at: crossing), folder)
    XCTAssertNil(child.selected)
    let box = child.panel.frame
    XCTAssertEqual(manager.browseTarget(at: CGPoint(x: box.midX, y: box.maxY - 12)), folder)
    XCTAssertEqual(
      manager.browseTarget(at: CGPoint(x: box.midX, y: row.midY)), entry.url(in: folder))
  }

  func testLipPrecedesChild() {
    let parent = CGRect(x: 0, y: 0, width: 224, height: 178)
    let child = CGRect(x: 238, y: 0, width: 224, height: 178)
    let early = LiquidGlass.reveal(child, left: false, originY: 90, time: 0.025, attached: true)
    XCTAssertEqual(early.width, 0)
    let path = LiquidGlass.outline(
      [parent, early], bridges: [CGRect(x: 224, y: 76, width: 14, height: 28)], progress: 0.08)
    XCTAssertTrue(path.contains(CGPoint(x: 227, y: 90)))
    XCTAssertFalse(path.contains(CGPoint(x: 237, y: 90)))
  }
}
