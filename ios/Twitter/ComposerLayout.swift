import SwiftUI
import WebKit

// One keyboard boundary for both web editors. UIKit updates it with the keyboard
// animation, including changes to the predictive bar and third-party keyboards.
final class KeyboardPage: UIView {
    let web: WKWebView

    init(_ web: WKWebView) {
        self.web = web
        super.init(frame: .zero)
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.translatesAutoresizingMaskIntoConstraints = false
        addSubview(web)
        NSLayoutConstraint.activate([
            web.leadingAnchor.constraint(equalTo: leadingAnchor),
            web.trailingAnchor.constraint(equalTo: trailingAnchor),
            web.topAnchor.constraint(equalTo: topAnchor),
            web.bottomAnchor.constraint(equalTo: keyboardLayoutGuide.topAnchor)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { return nil }
}

// The quick editor is the only scrolling region above its controls. SwiftUI
// handles the keyboard safe area. UIKit scrolls only the selected text range.
struct DraftEditor: UIViewRepresentable {
    @Binding var text: String
    @Binding var focused: Bool

    final class Field: UITextView {
        var needsFocus = false
        private var previousSize: CGSize = .zero

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window != nil && needsFocus { becomeFirstResponder() }
        }
        override func layoutSubviews() {
            super.layoutSubviews()
            guard bounds.size != previousSize else { return }
            previousSize = bounds.size
            revealSelection()
        }
        func revealSelection() {
            guard isFirstResponder, markedTextRange == nil, selectedRange.location != NSNotFound else { return }
            scrollRangeToVisible(selectedRange)
        }
    }

    final class Delegate: NSObject, UITextViewDelegate {
        var parent: DraftEditor
        init(_ parent: DraftEditor) { self.parent = parent }
        func textViewDidChange(_ view: UITextView) {
            parent.text = view.text
            (view as? Field)?.revealSelection()
        }
        func textViewDidBeginEditing(_ view: UITextView) { if !parent.focused { parent.focused = true } }
        func textViewDidEndEditing(_ view: UITextView) { if parent.focused { parent.focused = false } }
    }

    func makeCoordinator() -> Delegate { Delegate(self) }
    func makeUIView(context: Context) -> Field {
        let view = Field()
        view.accessibilityLabel = "Texto do tweet"
        view.accessibilityIdentifier = "QuickTweetEditor"
        view.backgroundColor = .clear
        view.font = .preferredFont(forTextStyle: .title3)
        view.adjustsFontForContentSizeCategory = true
        view.keyboardDismissMode = .interactive
        view.isScrollEnabled = true
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        view.delegate = context.coordinator
        return view
    }

    func updateUIView(_ view: Field, context: Context) {
        context.coordinator.parent = self
        if view.markedTextRange == nil && view.text != text {
            let old = view.text as NSString
            let before = view.selectedRange.location
            view.text = text
            let length = text.utf16.count
            let cursor = before >= old.length ? length : min(before, length)
            view.selectedRange = NSRange(location: cursor, length: 0)
            view.revealSelection()
        }
        view.needsFocus = focused
        if focused && !view.isFirstResponder && view.window != nil { view.becomeFirstResponder() }
        if !focused && view.isFirstResponder { view.resignFirstResponder() }
    }
}
