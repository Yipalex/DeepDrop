import Cocoa

enum FinderAccess {
  static let id = "com.apple.finder"
  @discardableResult
  static func allowed(prompt: Bool = false) -> Bool {
    var options: [String: Any] = [
      kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: prompt
    ]
    if #available(macOS 27.3, *) {
      // Resolve the 27.3 public key at runtime for builds made with an older SDK.
      // Fail closed if the target key is unavailable. Never issue a broad prompt.
      guard
        let symbol = dlsym(
          UnsafeMutableRawPointer(bitPattern: -2), "kAXTrustedCheckOptionTargetBundleIdentifier")
      else { return false }
      let key = symbol.assumingMemoryBound(to: CFString.self).pointee
      options[key as String] = id
    } else if prompt {
      // Older releases have no per-application prompt. Only offer the settings link.
      return AXIsProcessTrusted()
    }
    return AXIsProcessTrustedWithOptions(options as CFDictionary)
  }
}
