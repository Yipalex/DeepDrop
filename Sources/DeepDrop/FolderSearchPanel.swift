import AppKit

/// A nonactivating window keeps Finder active. Only a visible folder menu
/// can become key. The field editor handles composition and deletion locally.
final class FolderSearchPanel: NSPanel, NSTextFieldDelegate {
  weak var column: Column?
  let field = NSTextField()
  override var canBecomeKey: Bool { column != nil }

  func prepare(_ column: Column) {
    self.column = column
    field.isBordered = false
    field.drawsBackground = false
    field.focusRingType = .none
    field.alignment = .right
    field.textColor = .white
    field.font = .systemFont(ofSize: 12, weight: .medium)
    field.cell?.usesSingleLineMode = true
    field.cell?.isScrollable = true
    field.setAccessibilityLabel("在当前层查找文件夹")
    field.delegate = self
    field.frame = CGRect(
      x: column.canvas.bounds.width - 101, y: column.canvas.bounds.height - 23, width: 90,
      height: 18)
    field.autoresizingMask = [.minXMargin, .minYMargin]
    column.canvas.addSubview(field)
  }

  func focusSearch() {
    guard isVisible, let column, column.manager?.demo == false else { return }
    if !isKeyWindow { makeKey() }
    if field.currentEditor() == nil {
      makeFirstResponder(field)
      field.currentEditor()?.selectedRange = NSRange(
        location: (field.stringValue as NSString).length, length: 0)
    }
  }

  override func sendEvent(_ event: NSEvent) {
    if event.type == .keyDown, let column, let manager = column.manager, manager.active {
      if event.keyCode == 53 {
        if field.stringValue.isEmpty {
          manager.clear()
        } else {
          field.stringValue = ""
          column.filter("")
        }
        return
      }
      // Option is already held during preview. Avoid typing special glyphs.
      if event.modifierFlags.contains(.option),
        event.modifierFlags.intersection([.command, .control]).isEmpty,
        let text = event.charactersIgnoringModifiers, !text.isEmpty,
        text.unicodeScalars.allSatisfy({ CharacterSet.alphanumerics.contains($0) || $0 == " " }),
        let editor = field.currentEditor() as? NSTextView
      {
        editor.insertText(text, replacementRange: editor.selectedRange())
        return
      }
    }
    super.sendEvent(event)
  }
  func controlTextDidChange(_ obj: Notification) {
    guard (field.currentEditor() as? NSTextView)?.hasMarkedText() != true else { return }
    column?.filter(field.stringValue)
  }
}
