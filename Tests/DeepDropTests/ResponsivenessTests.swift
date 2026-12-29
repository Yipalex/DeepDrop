import AppKit
import XCTest
@testable import DeepDrop

final class ResponsivenessTests: XCTestCase {
  func testGlassWithCachedParentHasSameSilhouette() {
    let boxes = [CGRect(x: 0,y: 60,width: 60,height: 60),
      CGRect(x: 74,y: 0,width: 224,height: 140),CGRect(x: 312,y: 20,width: 224,height: 100)]
    let bridges = [CGRect(x: 60,y: 76,width: 14,height: 28),CGRect(x: 298,y: 48,width: 14,height: 28)]
    let prefix = LiquidGlass.outline(Array(boxes.prefix(2)), bridges: [bridges[0]], progress: 1)
    for progress in [0.08, 0.25, 0.65, 1.0] {
      var visible = boxes
      visible[2] = LiquidGlass.reveal(boxes[2], left: false, originY: 62,
        time: Config.menuAppearDuration * progress, attached: true)
      let original = LiquidGlass.outline(visible, bridges: bridges, progress: progress)
      let cached = LiquidGlass.outline(visible, bridges: bridges, progress: progress, prefix: prefix)
      for x in stride(from: 0.5, through: 536, by: 3) {
        for y in stride(from: 0.5, through: 140, by: 3) {
          let point = CGPoint(x: x, y: y)
          XCTAssertEqual(original.contains(point), cached.contains(point))
        }
      }
    }
  }

  func testCountAcrossPoolBoundaries() throws {
    let fm = FileManager.default
    let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try fm.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? fm.removeItem(at: root) }
    for i in 0..<133 { try Data().write(to: root.appendingPathComponent("sample-\(i)")) }
    XCTAssertEqual(FolderCounts.total(root),133)
    var calls = 0
    XCTAssertNil(FolderCounts.total(root) { calls += 1; return calls > 70 })
  }

  func testUpdatePolicy() throws {
    let path = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Resources/Info.plist")
    let settings = try XCTUnwrap(NSDictionary(contentsOf: path))
    XCTAssertEqual(settings["SUFeedURL"] as? String,
      "https://github.com/Yipalex/DeepDrop/releases/latest/download/appcast.xml")
    for key in ["SUVerifyUpdateBeforeExtraction","SURequireSignedFeed","SURequireFeedBundleIdentifier",
                "SUAutomaticallyUpdate","SUEnableAutomaticChecks"] {
      XCTAssertEqual(settings[key] as? Bool, true)
    }
    XCTAssertEqual(Data(base64Encoded: try XCTUnwrap(settings["SUPublicEDKey"] as? String))?.count,32)
  }
}

extension ResponsivenessTests {
  func testMaskPreservesOpacityAndNativeResolution() throws {
    _ = NSApplication.shared
    let path = CGPath(ellipseIn: CGRect(x: 2, y: 2, width: 16, height: 16), transform: nil)
    let image = LiquidGlass.mask(path, size: CGSize(width: 20,height: 20), scale: 2)
    let cg = try XCTUnwrap(image.cgImage(forProposedRect: nil, context: nil, hints: nil))
    XCTAssertEqual(cg.width, 40)
    XCTAssertEqual(cg.bitsPerPixel, 8)
    let target = try XCTUnwrap(CGContext(data:nil, width:40,height:40,bitsPerComponent:8,bytesPerRow:160,
      space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue))
    target.draw(cg,in:CGRect(x:0,y:0,width:40,height:40))
    let pixels = try XCTUnwrap(target.data?.assumingMemoryBound(to: UInt8.self))
    XCTAssertEqual(pixels[3],0)
    XCTAssertEqual(pixels[20*160+20*4+3],255)
  }
}
