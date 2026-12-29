import AppKit
import XCTest

@testable import DeepDrop

final class FolderDetailsTests: XCTestCase {
  func testMatchesNamesAndPinyin() {
    for key in ["项目", "xmzl", "xiangmu", "ZILIAO", "资料"] {
      XCTAssertTrue(FolderSearch.matches("项目资料", query: key), key)
    }
    XCTAssertTrue(FolderSearch.matches("Juniper Studio", query: "JUN"))
    XCTAssertFalse(FolderSearch.matches("Juniper Studio", query: "zzz"))
  }

  func testCountsVisibleRegularFilesOnly() throws {
    let fm = FileManager.default
    let folder = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? fm.removeItem(at: folder) }
    for name in ["2025", "2026/Invoices", "Empty", ".private"] {
      try fm.createDirectory(
        at: folder.appendingPathComponent(name), withIntermediateDirectories: true)
    }
    for name in ["2025/a", "2026/Invoices/b", "c", ".private/d", ".hidden"] {
      try Data().write(to: folder.appendingPathComponent(name))
    }
    try fm.createSymbolicLink(at: folder.appendingPathComponent("loop"), withDestinationURL: folder)
    XCTAssertEqual(FolderCounts.total(folder), 3)
    XCTAssertEqual(FolderCounts.total(folder.appendingPathComponent("Empty")), 0)
    XCTAssertNil(FolderCounts.total(folder, cancelled: { true }))
    XCTAssertNil(FolderCounts.total(folder.appendingPathComponent("loop")))
    XCTAssertNil(FolderCounts.total(fm.homeDirectoryForCurrentUser))
  }

  func testSearchResultsAndBridge() throws {
    _ = NSApplication.shared
    let manager = MenuController()
    manager.begin([])
    manager.browsing = true
    let entries = ["Archive", "客户文件", "Projects"].map {
      Entry(name: $0, folder: true, date: Date())
    }
    let screen = CGRect(x: 0, y: 0, width: 1050, height: 800)
    let origin = LiquidGlass.origin(CGRect(x: 960, y: 500, width: 64, height: 60), screen: screen)
    let root = URL(fileURLWithPath: "/Demo", isDirectory: true)
    let c = Column(root, entries, anchor: origin, leftward: true, screen: screen, manager: manager)
    manager.columns.append(c)
    defer { manager.clear() }
    XCTAssertEqual(c.originBox, origin)
    let bridge = try XCTUnwrap(c.bridge?.frame)
    XCTAssertEqual(bridge.maxX, origin.minX)
    let crossing = CGPoint(x: bridge.midX, y: bridge.midY)
    XCTAssertEqual(manager.browseTarget(at: crossing), root)
    func waitForSearch(_ text: String) {
      c.filter(text)
      let deadline = Date().addingTimeInterval(2)
      while c.unavailable && !c.entries.isEmpty && Date() < deadline {
        RunLoop.main.run(until: Date().addingTimeInterval(0.01))
      }
    }
    c.filter("Archive")
    waitForSearch("khwj")
    let point = CGPoint(x: c.panel.frame.midX, y: origin.midY)
    XCTAssertEqual(c.entries.map(\.name), ["客户文件"])
    XCTAssertEqual(manager.browseTarget(at: point), entries[1].url(in: root))
    waitForSearch("zzzz")
    XCTAssertTrue(c.entries.isEmpty)
    XCTAssertNil(manager.browseTarget(at: point))
    c.filter("")
    XCTAssertEqual(c.count, 3)
    XCTAssertEqual(c.panel.frame, c.originalBox)
  }
}
