import SwiftUI

/// The app's search field. Pass `isFocused` when the parent needs to drive focus (keyboard toolbars, submit);
/// omit it in sheets and the field manages its own.
struct AppSearchField: View {
    @Binding var text: String
    var placeholder: String
    var onSubmit: (() -> Void)?
    /// Applied to the inner `TextField` only, so UI tests can target it without matching other screens' fields.
    var accessibilityID: String?

    private let externalFocus: FocusState<Bool>.Binding?
    @FocusState private var ownFocus: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var isFocused: FocusState<Bool>.Binding { externalFocus ?? $ownFocus }

    init(
        text: Binding<String>,
        placeholder: String,
        isFocused: FocusState<Bool>.Binding? = nil,
        onSubmit: (() -> Void)? = nil,
        accessibilityID: String? = nil
    ) {
        _text = text
        self.placeholder = placeholder
        self.externalFocus = isFocused
        self.onSubmit = onSubmit
        self.accessibilityID = accessibilityID
    }

    var body: some View {
        HStack(spacing: AppTheme.spacing12) {
            HStack(spacing: AppTheme.spacing12) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(AppTheme.adaptiveHighEmphasis)
                    .font(.system(size: AppTheme.fontSize18, weight: .medium))

                if dynamicTypeSize.isAccessibilitySize {
                    // At accessibility sizes the field's own prompt wraps with it: a separate placeholder `Text`
                    // still read as clipped to Apple's audit at every size we gave it (F8 dispatch 49798121941,
                    // elementType 48). A vertical field types a newline on Return, so `onChange` turns it into a submit
                    // (and a pasted line break into a space).
                    styled(
                        TextField(
                            "",
                            text: $text,
                            prompt: Text(placeholder)
                                .foregroundStyle(AppTheme.textColor(opacity: AppTheme.disabledEmphasisOpacity)),
                            axis: .vertical
                        )
                    )
                    .lineLimit(1...)
                    .onChange(of: text) { _, newValue in
                        let result = Self.takingReturn(from: newValue)
                        if result.text != newValue { text = result.text }
                        guard result.submitted else { return }
                        isFocused.wrappedValue = false
                        onSubmit?()
                    }
                } else {
                    // One line, like the text field it stands in for: when Cancel narrows the field a wrapped
                    // placeholder left the cursor beside its first line (owner 2026-11-23).
                    ZStack(alignment: .leading) {
                        if text.isEmpty {
                            Text(placeholder)
                                .font(.callout)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                                .foregroundStyle(AppTheme.textColor(opacity: AppTheme.disabledEmphasisOpacity))
                                .allowsHitTesting(false)
                                // The field below carries it as its name; read once, not as separate text.
                                .accessibilityHidden(true)
                        }
                        styled(TextField("", text: $text))
                            .onSubmit { onSubmit?() }
                    }
                }

                if !text.isEmpty {
                    Button(action: { text = "" }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: AppTheme.fontSize18))
                            .foregroundStyle(AppTheme.adaptiveSubtitle)
                    }
                }
            }
            .padding(.horizontal, AppTheme.spacing16)
            .padding(.vertical, AppTheme.spacing14)
            .appCard(cornerRadius: AppTheme.cornerRadius12)

            if isFocused.wrappedValue {
                Button(
                    action: {
                        text = ""
                        isFocused.wrappedValue = false
                    },
                    label: {
                        Text("Cancel")
                            .font(.system(size: AppTheme.fontSize16, weight: .semibold))
                            .adaptiveForegroundColor()
                    }
                )
                .frame(minHeight: 44)
                .contentShape(Rectangle())
                .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .animation(.appSpring, value: isFocused.wrappedValue)
    }

    /// The field's shared look and identity, for both the one-line and the wrapping (accessibility size) field.
    private func styled(_ field: TextField<Text>) -> some View {
        field
            .focused(isFocused)
            .autocorrectionDisabled()
            .submitLabel(.done)
            .font(.callout)
            .adaptiveForegroundColor()
            .tint(AppTheme.textColor())
            .accessibilityLabel(placeholder)
            .accessibilityIdentifier(accessibilityID ?? "")
    }

    /// Return in the wrapping field types a newline rather than submitting. A newline at the end is that Return: it is
    /// stripped and reported as a submit. A line break inside the text (a pasted list) becomes one space, so
    /// "eggs\nmilk" stays two words and is not submitted (reviewer, F8: Groceries added "eggsmilk").
    nonisolated static func takingReturn(from text: String) -> (text: String, submitted: Bool) {
        guard text.contains(where: \.isNewline) else { return (text, false) }
        let submitted = text.last?.isNewline == true
        let joined = text.split(whereSeparator: \.isNewline).joined(separator: " ")
        return (joined, submitted)
    }
}
