import SwiftUI

/// A bordered field for a web address, as an AppKit field that measures its own font. SwiftUI
/// sometimes gave the `TextField` here another field's height, for the reason `NameField` gives.
struct URLField: NSViewRepresentable {
  @Binding var text: String
  let placeholder: String
  /// Runs on Return, which keeps focus in the field.
  let submit: () -> Void

  func makeNSView(context: Context) -> NSTextField {
    let field = Field(string: text)
    field.font = .preferredFont(forTextStyle: .body)
    // Without it, a pasted line break makes the field taller.
    field.usesSingleLineMode = true
    field.cell?.isScrollable = true
    field.cell?.sendsActionOnEndEditing = false
    field.placeholderString = placeholder
    field.delegate = context.coordinator
    field.target = context.coordinator
    field.action = #selector(Coordinator.submit)
    for name in [Notification.Name.NSUndoManagerDidUndoChange, .NSUndoManagerDidRedoChange] {
      NotificationCenter.default.addObserver(
        field, selector: #selector(Field.reportText), name: name, object: nil)
    }
    return field
  }

  func updateNSView(_ field: NSTextField, context: Context) {
    context.coordinator.parent = self
    // Setting the text moves the insertion point to the end, even to the same text, and ends an
    // input method's composition, which isn't in `text` yet.
    if (field.currentEditor() as? NSTextView)?.hasMarkedText() != true, field.stringValue != text {
      field.stringValue = text
    }
  }

  func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

  final class Coordinator: NSObject, NSTextFieldDelegate {
    var parent: URLField

    init(parent: URLField) { self.parent = parent }

    func controlTextDidChange(_ notification: Notification) {
      guard let field = notification.object as? NSTextField else { return }
      parent.text = field.stringValue
    }

    @MainActor @objc func submit() { parent.submit() }
  }

  private final class Field: NSTextField {
    override class var cellClass: AnyClass? {
      get { Cell.self }
      set {}
    }

    // AppKit reports no text change for an undo or a redo.
    @objc func reportText() {
      delegate?.controlTextDidChange?(
        Notification(name: NSControl.textDidChangeNotification, object: self))
    }
  }

  /// Keeps a typed text replacement shortcut (`omw`) as it is. The setting is the field editor's,
  /// which the window's other fields share, so it goes back when editing ends.
  private final class Cell: NSTextFieldCell {
    override func setUpFieldEditorAttributes(_ editor: NSText) -> NSText {
      let editor = super.setUpFieldEditorAttributes(editor)
      (editor as? NSTextView)?.isAutomaticTextReplacementEnabled = false
      return editor
    }

    override func endEditing(_ editor: NSText) {
      super.endEditing(editor)
      (editor as? NSTextView)?.isAutomaticTextReplacementEnabled =
        NSSpellChecker.isAutomaticTextReplacementEnabled
    }
  }
}
