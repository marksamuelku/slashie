import SwiftUI

/// A name in the editor (the workspace's, a launch group's), as an AppKit field. SwiftUI sizes a
/// `TextField` from a cache of its last three fonts' line heights, keyed by each font's address. It
/// doesn't keep the fonts alive, so a new font at a freed one's address gets the old font's height,
/// and the name was cut in half.
struct NameField: NSViewRepresentable {
  @Binding var name: String
  let font: NSFont
  let placeholder: String
  /// Runs on Return and when the field loses focus.
  let commit: () -> Void
  /// Runs on Esc. Nil lets Esc go on to the window.
  let cancel: (() -> Void)?

  func makeNSView(context: Context) -> NSTextField {
    let field = NSTextField(string: name)
    field.font = font
    field.isBordered = false
    field.drawsBackground = false
    field.focusRingType = .none
    field.lineBreakMode = .byClipping
    field.cell?.isScrollable = true
    field.placeholderString = placeholder
    field.delegate = context.coordinator
    return field
  }

  func updateNSView(_ field: NSTextField, context: Context) {
    context.coordinator.parent = self
    // Setting the text moves the insertion point to the end, even to the same text, and ends an
    // input method's composition, which isn't in `name` yet.
    if (field.currentEditor() as? NSTextView)?.hasMarkedText() != true, field.stringValue != name {
      field.stringValue = name
    }
  }

  // One line, also with line breaks pasted in: they go once the name is saved.
  func sizeThatFits(_ proposal: ProposedViewSize, nsView field: NSTextField, context: Context)
    -> CGSize?
  {
    guard let width = proposal.width, let font = field.font else { return nil }
    return CGSize(width: width, height: NSLayoutManager().defaultLineHeight(for: font))
  }

  func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

  final class Coordinator: NSObject, NSTextFieldDelegate {
    var parent: NameField

    init(parent: NameField) { self.parent = parent }

    func controlTextDidChange(_ notification: Notification) {
      guard let field = notification.object as? NSTextField else { return }
      parent.name = field.stringValue
    }

    // An undo reports no text change, and the character an input method commits as the field is
    // left is reported only after this call.
    func controlTextDidEndEditing(_ notification: Notification) {
      guard let field = notification.object as? NSTextField else { return }
      parent.name = field.stringValue
      parent.commit()
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool
    {
      guard selector == #selector(NSResponder.cancelOperation), let cancel = parent.cancel else {
        return false
      }
      cancel()
      return true
    }
  }
}

extension NSFont {
  /// `DESIGN.md`'s text styles. Not `systemFont(ofSize:weight:)`, whose lines are 2 pt shorter than
  /// the text style's.
  static var workspaceName: NSFont {
    NSFontManager.shared.convert(
      .preferredFont(forTextStyle: .largeTitle), toHaveTrait: .boldFontMask)
  }
  static var groupName: NSFont {
    NSFont(
      descriptor: NSFont.preferredFont(forTextStyle: .title2).fontDescriptor.addingAttributes([
        .traits: [NSFontDescriptor.TraitKey.weight: NSFont.Weight.semibold]
      ]), size: 0)!
  }
}
