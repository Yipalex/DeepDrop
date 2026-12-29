import XCTest

@testable import DeepDrop

final class ReceiptTests: XCTestCase {
  let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  var target: URL { root.appendingPathComponent("a/b/c/d") }
  var source: URL { root.appendingPathComponent("Report.txt") }
  override func setUpWithError() throws {
    try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
    try Data("original".utf8).write(to: source)
  }
  override func tearDownWithError() throws { try FileManager.default.removeItem(at: root) }

  func testMoveAndUndoBatchWithCollision() throws {
    let other = root.appendingPathComponent("Other.txt")
    let existing = target.appendingPathComponent("Report.txt")
    try Data("second".utf8).write(to: other)
    try Data("keep".utf8).write(to: existing)
    let receipts = try [source, other].map { try TransferReceipt($0, to: target, copy: false) }
    XCTAssertEqual(receipts.first?.output.lastPathComponent, "Report (2).txt")
    for item in receipts.reversed() { try item.undo() }
    XCTAssertEqual(try Data(contentsOf: source), Data("original".utf8))
    XCTAssertEqual(try Data(contentsOf: other), Data("second".utf8))
    XCTAssertEqual(try Data(contentsOf: existing), Data("keep".utf8))
    XCTAssertThrowsError(try receipts[0].undo())
  }
  func testUndoAfterMetadataOnlyChange() throws {
    let screenshot = root.appendingPathComponent("截屏2025-01-01 12.00.00.png")
    try FileManager.default.moveItem(at: source, to: screenshot)
    let receipt = try TransferReceipt(screenshot, to: target, copy: false)
    let value = Data("tag".utf8)
    let result = value.withUnsafeBytes {
      setxattr(receipt.output.path, "com.deepdrop.test.tag", $0.baseAddress, $0.count, 0, 0)
    }
    XCTAssertEqual(result, 0)
    try receipt.undo()
    XCTAssertEqual(try Data(contentsOf: screenshot), Data("original".utf8))
    XCTAssertFalse(FileManager.default.fileExists(atPath: receipt.output.path))
  }

  func testRefusesSameSizeContentEdit() throws {
    let receipt = try TransferReceipt(source, to: target, copy: false)
    let handle = try FileHandle(forWritingTo: receipt.output)
    try handle.write(contentsOf: Data("modified".utf8))
    try handle.close()
    try FileManager.default.setAttributes(
      [.modificationDate: Date(timeIntervalSince1970: 1234)], ofItemAtPath: receipt.output.path)
    XCTAssertThrowsError(try receipt.undo()) { error in
      XCTAssertEqual(error as? TransferReceipt.UndoError, .modified)
    }
    XCTAssertEqual(try Data(contentsOf: receipt.output), Data("modified".utf8))
  }

  func testRefusesReplacedParent() throws {
    let fm = FileManager.default
    let parent = root.appendingPathComponent("Original")
    try fm.createDirectory(at: parent, withIntermediateDirectories: false)
    let item = parent.appendingPathComponent("File")
    try fm.moveItem(at: source, to: item)
    let receipt = try TransferReceipt(item, to: target, copy: false)
    try fm.moveItem(at: parent, to: root.appendingPathComponent("Old"))
    try fm.createDirectory(at: parent, withIntermediateDirectories: false)
    XCTAssertThrowsError(try receipt.undo()) { error in
      XCTAssertEqual(error as? TransferReceipt.UndoError, .originalFolder)
    }
    XCTAssertFalse(fm.fileExists(atPath: item.path))
    XCTAssertTrue(fm.fileExists(atPath: receipt.output.path))
  }

  func testOriginalNameReused() throws {
    let r = try TransferReceipt(source, to: target, copy: false)
    try Data("new".utf8).write(to: source)
    XCTAssertThrowsError(try r.undo()) { error in
      XCTAssertEqual(error as? TransferReceipt.UndoError, .occupied)
    }
    XCTAssertEqual(try Data(contentsOf: source), Data("new".utf8))
    XCTAssertEqual(try Data(contentsOf: r.output), Data("original".utf8))
  }
  func testRefusesChangedCopy() throws {
    let r = try TransferReceipt(source, to: target, copy: true)
    try Data("changed".utf8).write(to: r.output)
    XCTAssertThrowsError(try r.undo()) { error in
      XCTAssertEqual(error as? TransferReceipt.UndoError, .modified)
    }
    XCTAssertEqual(try Data(contentsOf: r.output), Data("changed".utf8))
    XCTAssertEqual(try Data(contentsOf: source), Data("original".utf8))
  }
  func testRefusesReplacedItem() throws {
    let r = try TransferReceipt(source, to: target, copy: false)
    try Data("original".utf8).write(to: r.output, options: .atomic)
    XCTAssertThrowsError(try r.undo()) { error in
      XCTAssertEqual(error as? TransferReceipt.UndoError, .replaced)
    }
    XCTAssertFalse(FileManager.default.fileExists(atPath: source.path))
  }
  func testSameFolderDoesNotMakeUndoableMove() throws {
    let r = try TransferReceipt(source, to: root, copy: false)
    XCTAssertFalse(r.changed)
    XCTAssertThrowsError(try r.undo()) { error in
      XCTAssertEqual(error as? TransferReceipt.UndoError, .noChange)
    }
  }
  func testNotice() {
    XCTAssertEqual(DropNotice.duration, 4)
    XCTAssertEqual(DropNotice.message(for: target, copy: true, count: 2), "2 项已复制到 a › b › c › d")
  }
}
