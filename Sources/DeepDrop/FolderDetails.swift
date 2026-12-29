import Foundation

enum FolderSearch {
  static func normalize(_ value: String) -> String {
    value.folding(
      options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
      locale: Locale(identifier: "zh_Hans"))
  }

  static func matches(_ name: String, query: String) -> Bool {
    let key = normalize(query).trimmingCharacters(in: .whitespacesAndNewlines)
    if key.isEmpty || normalize(name).contains(key) { return true }
    guard key.allSatisfy({ $0.isASCII }), !name.allSatisfy({ $0.isASCII }),
      let latin = name.applyingTransform(.toLatin, reverse: false)
    else { return false }
    let words = normalize(latin).split(whereSeparator: { !$0.isLetter && !$0.isNumber })
    return words.joined().contains(key) || String(words.compactMap(\.first)).contains(key)
  }
}

/// NSCache is thread-safe. Swapping the cache on the main thread keeps old
/// operations from repopulating it after a drop or undo.
final class FolderCounts {
  private let queue = OperationQueue()
  private var cache = NSCache<NSURL, Value>()
  private final class Value: NSObject {
    let count: Int
    let expires = ProcessInfo.processInfo.systemUptime + 15
    init(_ count: Int) { self.count = count }
  }
  init() {
    queue.qualityOfService = .utility
    queue.maxConcurrentOperationCount = 1
    cache.countLimit = 256
  }

  func invalidate() {
    queue.cancelAllOperations()
    cache = NSCache<NSURL, Value>()
    cache.countLimit = 256
  }

  func schedule(_ url: URL, completion: @escaping (Int) -> Void) -> Operation {
    let op = BlockOperation()
    let values = cache
    op.addExecutionBlock { [weak op] in
      guard let op, !op.isCancelled else { return }
      let count: Int
      if let saved = values.object(forKey: url as NSURL),
        saved.expires > ProcessInfo.processInfo.systemUptime
      {
        count = saved.count
      } else {
        guard let total = Self.total(url, cancelled: { op.isCancelled }), !op.isCancelled else {
          return
        }
        count = total
        values.setObject(Value(total), forKey: url as NSURL)
      }
      DispatchQueue.main.async { if !op.isCancelled { completion(count) } }
    }
    // Allow rapid passes over rows to cancel counts before any recursive I/O.
    DispatchQueue.main.asyncAfter(deadline: .now() + Config.menuAppearDuration) { [weak self] in
      if !op.isCancelled { self?.queue.addOperation(op) }
    }
    return op
  }

  // Avoid probing protected locations simply because a parent was opened.
  static let excludedRoots: Set<String> = {
    let fm = FileManager.default
    var paths = Set([fm.homeDirectoryForCurrentUser.path, "/", "/Users", "/Volumes", "/System"])
    for location in [
      FileManager.SearchPathDirectory.desktopDirectory, .downloadsDirectory, .documentDirectory,
      .libraryDirectory, .picturesDirectory, .moviesDirectory, .musicDirectory,
    ] {
      if let url = fm.urls(for: location, in: .userDomainMask).first { paths.insert(url.path) }
    }
    return paths
  }()

  static func total(_ url: URL, cancelled: () -> Bool = { false }) -> Int? {
    guard !cancelled(), !excludedRoots.contains(url.path),
      let root = try? url.resourceValues(forKeys: [
        .volumeIsLocalKey, .isSymbolicLinkKey, .isPackageKey, .isDirectoryKey,
      ]),
      root.volumeIsLocal == true, root.isSymbolicLink != true, root.isDirectory == true,
      root.isPackage != true
    else { return nil }
    let keys: Set<URLResourceKey> = [
      .isRegularFileKey, .isSymbolicLinkKey, .isDirectoryKey, .isPackageKey, .isVolumeKey,
    ]
    var failed = false
    guard
      let items = FileManager.default.enumerator(
        at: url, includingPropertiesForKeys: Array(keys),
        options: [.skipsHiddenFiles, .skipsPackageDescendants],
        errorHandler: { _, _ in
          failed = true
          return false
        })
    else { return nil }
    var count = 0
    let end = ProcessInfo.processInfo.systemUptime + 2
    // Bound Foundation temporaries even for very large trees.
    while !failed {
      let finished = autoreleasepool { () -> Bool in
        for _ in 0..<64 {
          guard !cancelled(), ProcessInfo.processInfo.systemUptime < end else {
            failed = true
            return true
          }
          guard let item = items.nextObject() as? URL else { return true }
          guard let v = try? item.resourceValues(forKeys: keys) else {
            failed = true
            return true
          }
          if v.isSymbolicLink == true || v.isPackage == true { continue }
          if v.isDirectory == true {
            if v.isVolume == true || excludedRoots.contains(item.path) {
              failed = true
              return true
            }
          } else if v.isRegularFile == true {
            count += 1
          }
        }
        return false
      }
      if finished { break }
    }
    return failed || cancelled() ? nil : count
  }
}
