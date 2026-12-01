import SwiftUI

/// A text field that selects all its existing text the moment it gains focus, so
/// tapping in to rename something (e.g. the session title) lets you immediately
/// start typing a replacement instead of having to manually clear the old value.
/// Plain SwiftUI `TextField` has no such option pre-iOS 18, hence the UIKit bridge.
struct SelectAllTextField: UIViewRepresentable {
    @Binding var text: String
    var placeholder: String = ""
    var font: UIFont = .preferredFont(forTextStyle: .headline)
    var textAlignment: NSTextAlignment = .center
    var keyboardType: UIKeyboardType = .default
    /// Takes the keyboard as soon as it appears, with its text selected.
    var focusOnAppear = false
    // UIKit views don't participate in SwiftUI's Theme (a plain UITextField
    // defaults to black text), so the theme color has to be passed in and
    // reapplied in updateUIView explicitly on every re-render — otherwise this
    // field silently ignores whichever palette is active.
    var textColor: Color = Theme.textPrimary
    var placeholderColor: Color = Theme.textTertiary

    func makeUIView(context: Context) -> UITextField {
        let field = UITextField()
        field.delegate = context.coordinator
        field.font = font
        field.textAlignment = textAlignment
        field.keyboardType = keyboardType
        field.returnKeyType = .done
        // A long text takes the width it is given instead of the width it wants,
        // so it can't spread over its neighbors: it shrinks a little, then is
        // cut off with an ellipsis.
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.adjustsFontSizeToFitWidth = true
        field.minimumFontSize = 13
        field.addTarget(context.coordinator, action: #selector(Coordinator.textChanged), for: .editingChanged)
        if focusOnAppear {
            DispatchQueue.main.async { field.becomeFirstResponder() }
        }
        return field
    }

    func updateUIView(_ uiView: UITextField, context: Context) {
        // Not while typing: the model may tidy what it is given (names are
        // trimmed, a blank one refused), and writing that back mid-edit would
        // swallow the space just typed. Editing's end syncs the field instead.
        if !uiView.isFirstResponder, uiView.text != text {
            uiView.text = text
        }
        uiView.textColor = UIColor(textColor)
        uiView.attributedPlaceholder = NSAttributedString(
            string: placeholder,
            attributes: [.foregroundColor: UIColor(placeholderColor)]
        )
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text)
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var text: Binding<String>

        init(text: Binding<String>) {
            self.text = text
        }

        @objc func textChanged(_ sender: UITextField) {
            text.wrappedValue = sender.text ?? ""
        }

        func textFieldDidBeginEditing(_ textField: UITextField) {
            DispatchQueue.main.async {
                textField.selectAll(nil)
            }
        }

        /// Shows what the model kept, e.g. the old name if the field was left blank.
        func textFieldDidEndEditing(_ textField: UITextField) {
            textField.text = text.wrappedValue
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            textField.resignFirstResponder()
            return true
        }
    }
}

extension UIFont {
    /// The serif companion to a UIKit text style, so a `SelectAllTextField` can
    /// match `Theme.Typography`'s serif voice. SwiftUI expresses this as
    /// `.system(_, design: .serif)`; UIKit needs the descriptor dance, and falls
    /// back to the original font if the serif design isn't available.
    var serif: UIFont {
        guard let descriptor = fontDescriptor.withDesign(.serif) else { return self }
        return UIFont(descriptor: descriptor, size: pointSize)
    }

    /// The same text style at semibold, matching `Theme.Typography.bodyEmphasis`.
    var semibold: UIFont {
        let descriptor = fontDescriptor.addingAttributes([.traits: [UIFontDescriptor.TraitKey.weight: UIFont.Weight.semibold]])
        return UIFont(descriptor: descriptor, size: pointSize)
    }
}
