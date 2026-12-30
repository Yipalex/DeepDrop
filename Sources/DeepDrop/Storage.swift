import Cocoa

struct Entry {
  let name: String
  func url(in parent: URL) -> URL { parent.appendingPathComponent(name, isDirectory: folder) }
  let folder: Bool
  let date: Date
}
func directory(_ u: URL, cancelled: () -> Bool = { false }) throws -> [Entry] {
  let keys: Set<URLResourceKey> = [
    .isDirectoryKey, .isPackageKey, .contentModificationDateKey, .isSymbolicLinkKey,
  ]
  var failure: Error?
  guard
    let iterator = FileManager.default.enumerator(
      at: u, includingPropertiesForKeys: Array(keys),
      options: [.skipsHiddenFiles, .skipsSubdirectoryDescendants],
      errorHandler: { _, err in
        failure = err
        return false
      })
  else { throw CocoaError(.fileReadUnknown) }
  var folders = [Entry]()
  var files = [Entry]()
  while let item = iterator.nextObject() as? URL {
    if cancelled() { throw CancellationError() }
    autoreleasepool {
      guard let v = try? item.resourceValues(forKeys: keys) else { return }
      let folder = v.isDirectory == true && v.isPackage != true && v.isSymbolicLink != true
      let date = v.contentModificationDate ?? .distantPast
      if folder {
        folders.append(
          Entry(name: item.lastPathComponent, folder: true, date: date))
      } else if files.count < Config.maxVisibleRows || date > files.last!.date
      {
        let pos = files.firstIndex { $0.date < date } ?? files.count
        files.insert(Entry(name: item.lastPathComponent, folder: false, date: date), at: pos)
        if files.count > Config.maxVisibleRows { files.removeLast() }
      }
    }
  }
  if let failure { throw failure }
  if !folders.isEmpty {
    folders.sort {
      $0.name.localizedStandardCompare($1.name)
        == .orderedAscending
    }
    folders.append(contentsOf: files)
    return folders
  }
  return files
}

func transfer(_ src: URL, to dest: URL, copy: Bool) throws -> URL {
  let fm = FileManager.default
  let parent = src.deletingLastPathComponent().resolvingSymlinksInPath().standardizedFileURL
  let target = dest.resolvingSymlinksInPath().standardizedFileURL
  let real = src.resolvingSymlinksInPath().standardizedFileURL
  guard !target.pathComponents.starts(with: real.pathComponents) else {
    throw CocoaError(.fileWriteInvalidFileName)
  }
  if !copy && parent.path == target.path { return src }
  let ext = src.pathExtension.isEmpty ? "" : "." + src.pathExtension
  for n in 1...10000 {
    let name =
      n == 1
      ? src.lastPathComponent : src.deletingPathExtension().lastPathComponent + " (\(n))" + ext
    let out = target.appendingPathComponent(name)
    if fm.fileExists(atPath: out.path) { continue }
    if copy {
      try fm.copyItem(at: src, to: out)
    } else if renamex_np(src.path, out.path, UInt32(RENAME_EXCL)) != 0 {
      let code = errno
      if code == EEXIST { continue }
      throw NSError(
        domain: NSPOSIXErrorDomain, code: Int(code), userInfo: [NSFilePathErrorKey: src.path])
    }
    return out
  }
  throw CocoaError(.fileWriteFileExists)
}
func folderAt(_ point: CGPoint, top: CGFloat, finder: pid_t) -> (URL, CGRect)? {
  let system = AXUIElementCreateSystemWide()
  AXUIElementSetMessagingTimeout(system, 0.09)
  var element: AXUIElement?
  AXUIElementCopyElementAtPosition(system, Float(point.x), Float(top - point.y), &element)
  var pid: pid_t = 0
  guard var node = element, AXUIElementGetPid(node, &pid) == .success, pid == finder else {
    return nil
  }
  func attr(_ e: AXUIElement, _ key: String) -> CFTypeRef? {
    var value: CFTypeRef?
    AXUIElementCopyAttributeValue(e, key as CFString, &value)
    return value
  }
  func rect(_ e: AXUIElement) -> CGRect? {
    var p = CGPoint.zero
    var s = CGSize.zero
    guard let a = attr(e, "AXPosition"), let b = attr(e, "AXSize"),
      AXValueGetValue(a as! AXValue, .cgPoint, &p), AXValueGetValue(b as! AXValue, .cgSize, &s)
    else { return nil }
    return CGRect(x: p.x, y: top - p.y - s.height, width: s.width, height: s.height)
  }
  for _ in 0..<4 {
    let role = attr(node, "AXRole") as? String ?? ""
    if ["AXList", "AXScrollArea", "AXApplication", "AXWindow", "AXOutline", "AXTable", "AXBrowser"]
      .contains(role)
    {
      break
    }
    guard let box = rect(node), box.height < 350 else { break }
    var candidates = [node]
    if ["AXGroup", "AXCell", "AXRow"].contains(role) {
      candidates += (attr(node, "AXChildren") as? [AXUIElement] ?? []).prefix(8)
    }
    for e in candidates {
      guard let value = attr(e, "AXURL"),
        let raw = (value as? URL) ?? (value as? String).flatMap({ URL(string: $0) }), raw.isFileURL,
        let u = (raw as NSURL).filePathURL
      else { continue }
      guard let v = try? u.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey]),
        v.isDirectory == true, v.isPackage != true
      else { return nil }
      let frame =
        box.width > 300 ? CGRect(x: point.x - 32, y: box.minY, width: 64, height: box.height) : box
      return (u, frame.union(CGRect(x: point.x - 5, y: point.y - 5, width: 10, height: 10)))
    }
    guard let parent = attr(node, "AXParent") else { break }
    node = parent as! AXUIElement
  }
  return nil
}
