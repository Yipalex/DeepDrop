import AppKit
import XCTest
@testable import DeepDrop

final class MixedDirectoryTests: XCTestCase {
  private let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
  private var child: URL { root.appendingPathComponent("合同", isDirectory: true) }
  private let screen = CGRect(x: 0, y: 0, width: 1200, height: 820)
  private let anchor = CGRect(x: 1080, y: 650, width: 60, height: 60)

  override func setUpWithError() throws {
    _ = NSApplication.shared
    try FileManager.default.createDirectory(at: child.appendingPathComponent("归档"), withIntermediateDirectories: true)
    try Data().write(to: root.appendingPathComponent("报价.pdf"))
    try Data().write(to: root.appendingPathComponent(".hidden"))
    try Data().write(to: child.appendingPathComponent("协议.pdf"))
  }

  override func tearDownWithError() throws {
    try FileManager.default.removeItem(at: root)
  }

  private func point(_ c: Column, _ slot: Int) -> CGPoint {
    let row = c.panel.convertToScreen(c.rowRect(slot))
    return CGPoint(x: row.midX, y: row.midY)
  }

  private func start(_ menu: MenuController, preview: Bool) throws -> Column {
    menu.begin(preview ? [] : [root.appendingPathComponent("待移动.pdf")])
    menu.browsing = preview
    let c = Column(root, try directory(root), anchor: anchor, leftward: true, screen: screen, manager: menu)
    menu.columns.append(c)
    return c
  }

  func testNestedPreviewAndDropRows() throws {
    for preview in [true, false] {
      let menu = MenuController()
      defer { menu.clear() }
      let parent = try start(menu, preview: preview)
      XCTAssertEqual(parent.entries.map(\.name), ["合同", "报价.pdf"])
      XCTAssertEqual(parent.extraRows, 1)
      XCTAssertEqual(parent.destination(at: point(parent, 0)), root)
      XCTAssertEqual(parent.destination(at: point(parent, 1)), child)
      XCTAssertEqual(parent.destination(at: point(parent, 2)), root)
      if preview {
        XCTAssertEqual(menu.browseTarget(at: point(parent, 2)), root)
      }
      let folderPoint = point(parent, 1)
      menu.track(folderPoint)
      let deadline = Date().addingTimeInterval(2)
      while menu.columns.count == 1 && Date() < deadline {
        RunLoop.main.run(until: Date().addingTimeInterval(0.01))
      }
      guard menu.columns.count == 2 else { XCTFail("Child did not open"); continue }
      let sub = menu.columns[1]
      XCTAssertEqual(sub.anchorY, folderPoint.y, accuracy: 0.5)
      XCTAssertEqual(sub.entries.map(\.name), ["归档", "协议.pdf"])
      XCTAssertEqual(sub.destination(at: point(sub, 0)), child)
      XCTAssertEqual(sub.destination(at: point(sub, 2)), child)
      menu.track(point(sub, 2))
      XCTAssertNil(sub.selected)
      menu.track(point(parent, 0))
      XCTAssertEqual(menu.columns.count, 1)
      XCTAssertNil(parent.selected)
      if !preview {
        let before = parent.panel.frame
        parent.confirm(root.appendingPathComponent("新文件.pdf"), name: "新文件.pdf")
        XCTAssertEqual(parent.panel.frame, before)
        XCTAssertEqual(parent.canvas.confirmation, "新文件.pdf")
      }
    }
  }

  func testFileHoverCancelsPendingFolderAndFilteredFileStaysInParent() throws {
    let menu = MenuController()
    defer { menu.clear() }
    let c = try start(menu, preview: true)
    menu.track(point(c, 1))
    menu.track(point(c, 2))
    RunLoop.main.run(until: Date().addingTimeInterval(0.16))
    XCTAssertNil(c.selected)
    XCTAssertEqual(menu.columns.count, 1)
    c.filter("pdf")
    let deadline = Date().addingTimeInterval(2)
    while c.unavailable && Date() < deadline {
      RunLoop.main.run(until: Date().addingTimeInterval(0.01))
    }
    XCTAssertEqual(c.entries.map(\.name), ["报价.pdf"])
    XCTAssertEqual(menu.browseTarget(at: point(c, 1)), root)
    c.filter("")
    XCTAssertEqual(c.panel.frame, c.originalBox)
    XCTAssertEqual(menu.browseTarget(at: point(c, 1)), child)
  }

  func testScrolledMixedListingKeepsCurrentFolderRowAndBoundedRecentFiles() throws {
    for i in 0..<26 {
      let url = root.appendingPathComponent("file-\(i).txt")
      try Data().write(to: url)
      try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: Double(i + 1000))],
                                            ofItemAtPath: url.path)
    }
    let menu = MenuController()
    defer { menu.clear() }
    let c = try start(menu, preview: false)
    XCTAssertEqual(c.entries.count, 1 + Config.maxVisibleRows)
    XCTAssertEqual(c.entries.prefix(3).map(\.name), ["合同", "报价.pdf", "file-25.txt"])
    let bottom = CGPoint(x: c.panel.frame.midX, y: c.panel.frame.minY + 7)
    menu.track(bottom)
    XCTAssertEqual(c.offset, 1)
    XCTAssertEqual(c.index(point(c, 1)), 1)
    XCTAssertNil(c.index(point(c, 0)))
    XCTAssertEqual(c.destination(at: bottom), root)
    XCTAssertEqual(c.destination(at: point(c, 0)), root)
  }
}
