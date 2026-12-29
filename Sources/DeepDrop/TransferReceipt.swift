import Cocoa

private struct FileStamp: Equatable {
  let device: dev_t
  let inode: ino_t
  let modifiedSeconds: Int
  let modifiedNanos: Int
  let size: off_t

  init?(_ url: URL) {
    var info = stat()
    guard lstat(url.path, &info) == 0 else { return nil }
    device = info.st_dev
    inode = info.st_ino
    // Finder and sync services can change extended attributes after the drop.
    // ctime tracks those changes too. Compare the data modification time instead.
    modifiedSeconds = info.st_mtimespec.tv_sec
    modifiedNanos = info.st_mtimespec.tv_nsec
    size = info.st_size
  }

  func sameItem(as other: FileStamp) -> Bool {
    device == other.device && inode == other.inode
  }
}

struct TransferReceipt {
  let original: URL
  let output: URL
  let copy: Bool
  private let stamp: FileStamp?
  private let parent: FileStamp?

  init(_ source: URL, to destination: URL, copy: Bool) throws {
    self.copy = copy
    // Preserve the path before moving, even for a Finder file-reference URL.
    original = URL(fileURLWithPath: source.path, isDirectory: source.hasDirectoryPath)
    parent = copy ? nil : FileStamp(original.deletingLastPathComponent().resolvingSymlinksInPath())
    output = try transfer(original, to: destination, copy: copy)
    stamp = FileStamp(output)
  }

  var changed: Bool { copy || original.path != output.path }

  func undo() throws {
    guard changed else { throw UndoError.noChange }
    guard let stamp, let current = FileStamp(output) else { throw UndoError.unavailable }
    guard stamp.sameItem(as: current) else { throw UndoError.replaced }
    guard stamp == current else { throw UndoError.modified }
    if copy {
      // Never permanently remove a copy, even on volumes without a Trash.
      try FileManager.default.trashItem(at: output, resultingItemURL: nil)
    } else {
      guard let parent,
        let directory = FileStamp(original.deletingLastPathComponent().resolvingSymlinksInPath()),
        parent.sameItem(as: directory)
      else {
        throw UndoError.originalFolder
      }
      guard renamex_np(output.path, original.path, UInt32(RENAME_EXCL)) == 0 else {
        let code = errno
        if code == EEXIST { throw UndoError.occupied }
        throw NSError(
          domain: NSPOSIXErrorDomain, code: Int(code), userInfo: [NSFilePathErrorKey: original.path]
        )
      }
    }
  }

  enum UndoError: LocalizedError {
    case noChange, unavailable, replaced, modified, originalFolder, occupied
    var errorDescription: String? {
      switch self {
      case .noChange: return "项目没有移动，无需撤销。"
      case .unavailable: return "无法读取投放后的项目，请确认它仍在目标文件夹中且可访问。"
      case .replaced: return "目标位置的项目已被替换，未执行撤销。"
      case .modified: return "项目的大小或修改时间已变化，未执行撤销。"
      case .originalFolder: return "原文件夹已被替换、移走或无法访问，未执行撤销。"
      case .occupied: return "原位置已有同名项目，未覆盖。"
      }
    }
  }
}
