import XCTest

@testable import DeepDrop

final class StorageTests: XCTestCase {
  let base = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  var dest: URL { base.appendingPathComponent("Clients/Juniper Studio/2026/Invoices") }
  var src: URL { base.appendingPathComponent("单据.pdf") }
  override func setUpWithError() throws {
    try FileManager.default.createDirectory(at: dest, withIntermediateDirectories: true)
    try Data("new".utf8).write(to: src)
  }
  override func tearDownWithError() throws { try FileManager.default.removeItem(at: base) }
  func testFourLevels() throws {
    let out = try transfer(src, to: dest, copy: false)
    XCTAssertFalse(FileManager.default.fileExists(atPath: src.path))
    XCTAssertEqual(try Data(contentsOf: out), Data("new".utf8))
    XCTAssertEqual(try directory(base).map { $0.name }, ["Clients"])
    XCTAssertEqual(
      try directory(dest).first?.url(in: dest).resolvingSymlinksInPath().path,
      out.resolvingSymlinksInPath().path)
  }
  func testCopyCollision() throws {
    let old = dest.appendingPathComponent("单据.pdf")
    try Data("old".utf8).write(to: old)
    let out = try transfer(src, to: dest, copy: true)
    XCTAssertEqual(out.lastPathComponent, "单据 (2).pdf")
    XCTAssertEqual(try Data(contentsOf: src), try Data(contentsOf: out))
    XCTAssertEqual(try Data(contentsOf: old), Data("old".utf8))
  }
  func testNoRecursion() { XCTAssertThrowsError(try transfer(base, to: dest, copy: false)) }
  func testSameFolder() throws { XCTAssertEqual(try transfer(src, to: base, copy: false), src) }
  func testFailedMove() {
    XCTAssertThrowsError(try transfer(src, to: dest.appendingPathComponent("missing"), copy: false))
    XCTAssertTrue(FileManager.default.fileExists(atPath: src.path))
  }

  func testBoundedPreview() throws {
    for i in 0..<120 {
      let item = dest.appendingPathComponent("file-\(i)")
      try Data().write(to: item)
      try FileManager.default.setAttributes(
        [.modificationDate: Date(timeIntervalSince1970: Double(i + 1000))], ofItemAtPath: item.path)
    }
    let result = try directory(dest)
    XCTAssertEqual(result.count, Config.maxVisibleRows)
    XCTAssertEqual(result.first?.name, "file-119")
    XCTAssertEqual(result.last?.name, "file-100")
  }
  func testBrowserIsolation() {
    let menu = MenuController()
    menu.begin([])
    menu.browsing = true
    menu.pressed = true
    XCTAssertNil(menu.browseTarget(at: .zero))
    menu.clear()
    XCTAssertFalse(menu.browsing)
    XCTAssertFalse(menu.pressed)
    XCTAssertFalse(menu.active)
  }
  func testCancelledDirectoryScan() {
    XCTAssertThrowsError(try directory(base, cancelled: { true })) {
      XCTAssertTrue($0 is CancellationError)
    }
  }
  func testNamesKeepPathComponents() throws {
    let name = "样本 #1 %20 🐈"
    let child = dest.appendingPathComponent(name, isDirectory: true)
    try FileManager.default.createDirectory(at: child, withIntermediateDirectories: true)
    let entry = try XCTUnwrap(directory(dest).first)
    XCTAssertEqual(entry.url(in: dest).path, child.path)
  }
}
