import CryptoKit
import Foundation

func require(_ condition: Bool, _ reason: String) throws {
  if !condition { throw NSError(domain: "DeepDrop", code: 1, userInfo: [NSLocalizedDescriptionKey: reason]) }
}

func verify() throws {
  let folder = URL(fileURLWithPath: CommandLine.arguments[1])
  let info = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[2]))
  let plist = try PropertyListSerialization.propertyList(from: info, format: nil) as? [String: Any]
  guard let key = plist?["SUPublicEDKey"] as? String, let bytes = Data(base64Encoded: key),
    let version = plist?["CFBundleShortVersionString"] as? String,
    let build = plist?["CFBundleVersion"] as? String else { throw CocoaError(.fileReadCorruptFile) }
  let publicKey = try Curve25519.Signing.PublicKey(rawRepresentation: bytes)
  let feed = try Data(contentsOf: folder.appendingPathComponent("appcast.xml"))
  guard let start = feed.range(of: Data("<!-- sparkle-signatures:".utf8))?.lowerBound,
    let footer = String(data: feed[start...], encoding: .utf8),
    let line = footer.split(separator: "\n").first(where: { $0.hasPrefix("edSignature: ") }),
    let signature = Data(base64Encoded: String(line.dropFirst("edSignature: ".count)))
  else { throw CocoaError(.fileReadCorruptFile) }
  try require(publicKey.isValidSignature(signature, for: feed.prefix(start)), "Invalid feed signature")
  let xml = try XMLDocument(data: feed)
  func value(_ path: String) throws -> String {
    let nodes = try xml.nodes(forXPath: "/rss/channel/" + path)
    guard nodes.count == 1, let text = nodes.first?.stringValue else { throw CocoaError(.fileReadCorruptFile) }
    return text
  }
  try require(try value("sparkle:bundleIdentifier") == "com.ximo.deepdrop", "Invalid bundle ID")
  try require(try value("item/sparkle:version") == build, "Invalid build")
  let name = "DeepDrop-\(version)-arm64.zip"
  let expected = "https://github.com/Yipalex/DeepDrop/releases/download/v\(version)/\(name)"
  try require(try value("item/enclosure/@url") == expected, "Invalid URL")
  let zip = try Data(contentsOf: folder.appendingPathComponent(name), options: .mappedIfSafe)
  try require(try value("item/enclosure/@length") == String(zip.count), "Invalid length")
  let sig = try value("item/enclosure/@sparkle:edSignature")
  try require(publicKey.isValidSignature(Data(base64Encoded: sig) ?? Data(), for: zip), "Invalid archive signature")
  print("Verified signed feed and archive for DeepDrop \(version) (\(build))")
}
do { try verify() } catch { print(error); exit(1) }
