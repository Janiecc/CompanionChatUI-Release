import SwiftUI
import UIKit

/// A stable, ordinary UITextView. Attachments never become its inputView;
/// UIKit owns the selected keyboard, candidate bar and marked-text lifecycle.
struct ChatComposerEditor: UIViewRepresentable {
    @Binding var text: String
    @Binding var surface: ChatWindowInputState.Surface
    let availableHeight: CGFloat?
    /// Standalone emoji tier while the draft is eligible.
    /// Nil keeps the existing 16pt body font.
    var largeEmojiPointSize: CGFloat? = nil
    /// Wallpaper scene for foreground colors: deep wallpaper switches the
    /// text and caret to a white base; light keeps the system .label and
    /// default tint. Judged by the wallpaper scene, not system Dark Mode.
    var scene: ChatWallpaperScene = .lightBlue
    var onNativeView: ((UITextView) -> Void)? = nil
    var onHeightChange: ((CGFloat) -> Void)? = nil
    /// Fires only for a real native edit (`textViewDidChange`). Programmatic
    /// SwiftUI echoes never call it, so batching can tell typing from a
    /// send-driven clear. The second value is `markedTextRange != nil`.
    var onUserEdit: ((_ text: String, _ isComposingMarkedText: Bool) -> Void)? = nil

    /// The exact body font the composer uses when no large-emoji draft is
    /// active. Shared with ChatWindowView so send-time resting heights match
    /// the native editor instead of inheriting the enlarged emoji font.
    static func bodyFont(for traits: UITraitCollection? = nil) -> UIFont {
        let base = UIFont(name: "PingFangSC-Regular", size: 16) ?? .systemFont(ofSize: 16)
        let metrics = UIFontMetrics(forTextStyle: .body)
        if let traits {
            return metrics.scaledFont(for: base, compatibleWith: traits)
        }
        return metrics.scaledFont(for: base)
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIView(context: Context) -> ChatComposerTextView {
        let view = ChatComposerTextView()
        view.backgroundColor = .clear
        view.clipsToBounds = true
        view.isScrollEnabled = true
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.adjustsFontForContentSizeCategory = true
        view.returnKeyType = .default
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.accessibilityLabel = "消息输入框"
        view.accessibilityHint = "当前为本地 Mock，回车换行，右侧按钮发送"
        view.accessibilityIdentifier = "chat.window.draft"
        view.delegate = context.coordinator
        view.onHeightChange = onHeightChange
        view.availableHeight = availableHeight
        let focusTap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.focusTapped))
        focusTap.cancelsTouchesInView = false
        focusTap.delegate = context.coordinator
        view.addGestureRecognizer(focusTap)
        context.coordinator.textView = view
        view.onRequestKeyboard = { [weak coordinator = context.coordinator] in
            coordinator?.requestKeyboard()
        }
        view.onWindowAttached = { [weak coordinator = context.coordinator] in
            coordinator?.applySurface()
        }
        onNativeView?(view)
        return view
    }

    func updateUIView(_ view: ChatComposerTextView, context: Context) {
        context.coordinator.parent = self
        view.onHeightChange = onHeightChange
        view.availableHeight = availableHeight
        let bodyFont = Self.bodyFont(for: view.traitCollection)
        let font = largeEmojiPointSize.map { UIFont.systemFont(ofSize: $0) } ?? bodyFont
        // Setting the same font during transcript updates still invalidates
        // UITextView layout and can pull a scrolled draft back to its caret.
        if view.font != font {
            view.font = font
            view.setNeedsLayout()
        }
        let targetColor: UIColor = scene == .deepBlue ? .white : .black
        if view.textColor != targetColor { view.textColor = targetColor }
        // Caret (and selection handles) follow the wallpaper scene: white on
        // the deep wallpaper, the system default otherwise.
        view.tintColor = scene == .deepBlue ? .white : nil
        // Do not interrupt an in-progress composition with a model echo.
        // An explicit Send clearing the draft still clears the native editor.
        if view.text != text, text.isEmpty || view.markedTextRange == nil {
            view.text = text
            view.setNeedsLayout()
        }
        context.coordinator.applySurface()
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: ChatComposerTextView,
                      context: Context) -> CGSize? {
        guard let width = proposal.width, width > 0 else { return nil }
        let lineHeight = uiView.font?.lineHeight ?? 22
        let fitting = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        let height = ChatComposerEditorMetrics.height(fitting: fitting.height, lineHeight: lineHeight,
                                                     availableHeight: availableHeight)
        return CGSize(width: width, height: min(height, proposal.height ?? height))
    }

    static func dismantleUIView(_ view: ChatComposerTextView, coordinator: Coordinator) {
        coordinator.stopObserving()
        view.delegate = nil
        view.onRequestKeyboard = nil
        view.onWindowAttached = nil
        view.onHeightChange = nil
        view.resignFirstResponder()
    }

    final class Coordinator: NSObject, UITextViewDelegate, UIGestureRecognizerDelegate {
        var parent: ChatComposerEditor
        weak var textView: ChatComposerTextView?
        private var isApplyingSurface = false
        private var focusUpdateScheduled = false
        private var isActive = true

        init(parent: ChatComposerEditor) {
            self.parent = parent
            super.init()
        }

        func stopObserving() {
            isActive = false
            NotificationCenter.default.removeObserver(self)
        }

        func applySurface() {
            // Focus may synchronously post keyboard notifications. Coalesce it
            // onto the next UIKit turn, outside updateUIView's rendering pass.
            // This is not a timed transition or a retry; always read the latest
            // requested surface when applying the one pending focus command.
            guard isActive, !focusUpdateScheduled else { return }
            focusUpdateScheduled = true
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.focusUpdateScheduled = false
                guard self.isActive else { return }
                self.synchronizeFocus()
            }
        }

        private func synchronizeFocus() {
            guard let view = textView, view.window != nil else { return }
            isApplyingSurface = true
            defer { isApplyingSurface = false }
            if parent.surface == .keyboard {
                if !view.isFirstResponder {
                    view.becomeFirstResponder()
                }
            } else if view.isFirstResponder {
                view.resignFirstResponder()
            }
        }

        func requestKeyboard() { parent.surface = .keyboard }

        @objc func focusTapped() { requestKeyboard() }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            true
        }

        func textViewDidChange(_ textView: UITextView) {
            if parent.text != textView.text { parent.text = textView.text }
            // The native edit signal for issue #214: a real keystroke or IME
            // composition update. `updateUIView` writes never reach this.
            parent.onUserEdit?(textView.text, textView.markedTextRange != nil)
            textView.setNeedsLayout()
        }

        func textViewDidBeginEditing(_ textView: UITextView) {
            guard !isApplyingSurface, parent.surface != .keyboard else { return }
            parent.surface = .keyboard
        }

        func textViewDidEndEditing(_ textView: UITextView) {
            // A late blur from opening attachments must not dismiss the panel.
            guard !isApplyingSurface, parent.surface == .keyboard else { return }
            parent.surface = .idle
        }
    }
}

final class ChatComposerTextView: UITextView {
    var onRequestKeyboard: (() -> Void)?
    var onWindowAttached: (() -> Void)?
    var onHeightChange: ((CGFloat) -> Void)?
    var availableHeight: CGFloat? {
        didSet {
            if availableHeight != oldValue { setNeedsLayout() }
        }
    }
    private var reportedHeight: CGFloat = -1

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 0 else { return }
        let fitting = sizeThatFits(CGSize(width: bounds.width, height: .greatestFiniteMagnitude))
        let height = ChatComposerEditorMetrics.height(fitting: fitting.height, lineHeight: font?.lineHeight ?? 22,
                                                     availableHeight: availableHeight)
        guard abs(height - reportedHeight) > 0.5 else { return }
        reportedHeight = height
        // Publish the measured bound after this layout pass, without touching
        // focus, marked text, keyboard guides or the input-surface state.
        DispatchQueue.main.async { [weak self] in
            guard let self, self.window != nil else { return }
            // Sending may have cleared the draft since measurement. Never
            // restore an outdated editor height.
            let current = self.sizeThatFits(CGSize(width: self.bounds.width, height: .greatestFiniteMagnitude))
            let latest = ChatComposerEditorMetrics.height(fitting: current.height, lineHeight: self.font?.lineHeight ?? 22,
                                                         availableHeight: self.availableHeight)
            self.reportedHeight = latest
            self.onHeightChange?(latest)
        }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        if !isFirstResponder { onRequestKeyboard?() }
        super.touchesBegan(touches, with: event)
    }

    override func accessibilityActivate() -> Bool {
        onRequestKeyboard?()
        return super.accessibilityActivate()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { onWindowAttached?() }
    }
}

private enum ChatComposerEditorMetrics {
    static func height(fitting: CGFloat, lineHeight: CGFloat, availableHeight: CGFloat?) -> CGFloat {
        let limit = min(lineHeight * 15, availableHeight ?? .greatestFiniteMagnitude)
        return max(lineHeight, min(fitting, limit))
    }
}
