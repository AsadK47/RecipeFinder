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

                // One line, like the text field it stands in for: when Cancel narrows the field a wrapped
                // placeholder left the cursor beside its first line (owner 2026-11-23). At accessibility sizes one
                // line truncates to a word or two, so it wraps there with the cursor on its first line.
                ZStack(alignment: dynamicTypeSize.isAccessibilitySize ? .topLeading : .leading) {
                    if text.isEmpty {
                        Text(placeholder)
                            .font(.callout)
                            // No cap at AX sizes: 3 lines still clipped "What would you like to eat?" at AX XXXL
                            // (269×181 pt, F8 audit dispatch 49772118801).
                            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                            // Full size at AX sizes: it wraps instead, and shrunk text still read as clipped to the
                            // audit at the same 269×181 pt with no line cap (F8 dispatch 49778991873).
                            .minimumScaleFactor(dynamicTypeSize.isAccessibilitySize ? 1 : 0.8)
                            // Its own height for the width: the field's one-line height otherwise capped it at one
                            // truncated line at AX sizes ("What would yo…", F8 audit dispatch 49756387457).
                            .fixedSize(horizontal: false, vertical: true)
                            // The field's full width, so the frame isn't drawn tight to the longest wrapped line.
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .foregroundStyle(AppTheme.textColor(opacity: AppTheme.disabledEmphasisOpacity))
                            .allowsHitTesting(false)
                            // The field below carries it as its name; read once, not as separate text.
                            .accessibilityHidden(true)
                    }
                    TextField("", text: $text)
                        .focused(isFocused)
                        .autocorrectionDisabled()
                        .submitLabel(.done)
                        .onSubmit { onSubmit?() }
                        .font(.callout)
                        .adaptiveForegroundColor()
                        .tint(AppTheme.textColor())
                        .accessibilityLabel(placeholder)
                        .accessibilityIdentifier(accessibilityID ?? "")
                }
                // At AX sizes the wrapped placeholder is taller than the one-line field; a tap on its lower lines
                // focuses the field too, rather than landing on nothing (challenger, F8).
                .contentShape(Rectangle())
                .onTapGesture { isFocused.wrappedValue = true }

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
}
