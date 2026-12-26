import SwiftUI

struct RecipeDeleteConfirmationSheet: View {
    let recipeName: String
    @Binding var dontAskAgain: Bool
    let onConfirm: () -> Void
    let onCancel: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// Measured, so the sheet is as tall as this recipe's name and the text size need; the system caps it at the screen.
    @State private var messageHeight: CGFloat = 344
    @State private var answersHeight: CGFloat = 144

    private static let grabberHeight: CGFloat = 5

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 0) {
                RoundedRectangle(cornerRadius: AppTheme.cornerRadius3)
                    .fill(AppTheme.subtleStroke)
                    .frame(width: AppTheme.iconSize40, height: Self.grabberHeight)
                    .padding(.top, AppTheme.spacing12)

                // The message scrolls and the answers stay below it, so larger text can't push them off the sheet.
                ScrollView {
                    message
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { messageHeight = $0 }
                }
                .scrollBounceBehavior(.basedOnSize)

                answers
                    .layoutPriority(1)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { answersHeight = $0 }
            }
        }
        .presentationDetents([.height(AppTheme.spacing12 + Self.grabberHeight + messageHeight + answersHeight)])
        .presentationDragIndicator(.hidden)
    }

    private var message: some View {
        VStack(spacing: AppTheme.spacing20) {
            // Decoration: at the accessibility sizes its room goes to the words.
            if !dynamicTypeSize.isAccessibilitySize {
                IconBadge(systemName: "fork.knife.circle.fill", tint: .orange, diameter: AppTheme.width80,
                          iconSize: AppTheme.fontSize50, weight: .regular)
            }

            VStack(spacing: AppTheme.spacing12) {
                Text("Remove this recipe?")
                    .font(.title2)
                    .fontWeight(.bold)
                    .adaptiveForegroundColor()

                Text(recipeName.isEmpty ? "This recipe will be removed from your collection." : "\(recipeName) will be removed from your collection.")
                    .font(.body)
                    .adaptiveForegroundColor(opacity: AppTheme.nearSolidOpacity)

                Text("This can't be undone, but you can always import it again! 📖")
                    .font(.subheadline)
                    .adaptiveForegroundColor(opacity: AppTheme.subduedEmphasisOpacity)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)

            Button(action: {
                dontAskAgain.toggle()
                HapticManager.shared.selection()
            }) {
                HStack(spacing: AppTheme.spacing12) {
                    Image(systemName: dontAskAgain ? "checkmark.square.fill" : "square")
                        .font(.title3)
                        .foregroundStyle(dontAskAgain ? AppTheme.accentColor : AppTheme.textColor(opacity: AppTheme.mediumEmphasisOpacity))
                        .accessibilityHidden(true)

                    Text("Don't ask me again")
                        .font(.subheadline)
                        .adaptiveForegroundColor()

                    Spacer()
                }
                // 48, not 44: iOS draws a part-height sheet at 96%, which left 42 pt to hit.
                .frame(maxWidth: .infinity, minHeight: 48)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // A custom checkbox is otherwise silent about its state in VoiceOver.
            .accessibilityAddTraits(dontAskAgain ? .isSelected : [])
            .accessibilityValue(dontAskAgain ? "On" : "Off")
        }
        .padding(.horizontal, AppTheme.spacing24)
        .padding(.vertical, AppTheme.spacing16)
    }

    private var answers: some View {
        VStack(spacing: AppTheme.spacing12) {
            Button(action: {
                HapticManager.shared.light()
                onConfirm()
            }) {
                Text("Remove Recipe")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, AppTheme.spacing16)
                    .background(AppTheme.destructiveFill)
                    .cornerRadius(AppTheme.cornerRadius12)
            }
            .buttonStyle(.plain)

            Button(action: {
                HapticManager.shared.light()
                onCancel()
            }) {
                Text("Keep It")
                    .font(.headline)
                    .adaptiveForegroundColor()
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, AppTheme.spacing16)
                    .background(AppTheme.subtleFill)
                    .cornerRadius(AppTheme.cornerRadius12)
            }
            .buttonStyle(.plain)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, AppTheme.spacing24)
        .padding(.vertical, AppTheme.spacing12)
    }
}

/// The one recipe-delete flow (list long-press and detail menu): honours "don't ask again", otherwise confirms via
/// `RecipeDeleteConfirmationSheet`. Callers set `pending`; the delete runs after the sheet is gone so `onDeleted`
/// (e.g. popping the detail screen) never races the sheet's own dismissal.
private struct RecipeDeleteFlowModifier: ViewModifier {
    @Binding var pending: RecipeModel?
    let onDeleted: (RecipeModel) -> Void

    @Environment(\.recipeStore) private var recipeStore
    @AppStorage(PreferenceKey.skipRecipeDeleteConfirmation.rawValue) private var skipConfirmation: Bool = false
    @State private var confirming: RecipeModel?
    @State private var confirmed: RecipeModel?
    @State private var dontAskAgain = false

    func body(content: Content) -> some View {
        content
            .onChange(of: pending) { _, recipe in
                guard let recipe else { return }
                pending = nil
                if skipConfirmation {
                    delete(recipe)
                } else {
                    confirming = recipe
                    HapticManager.shared.warning()
                }
            }
            .sheet(item: $confirming, onDismiss: finishConfirmedDelete) { recipe in
                RecipeDeleteConfirmationSheet(
                    recipeName: recipe.name,
                    dontAskAgain: $dontAskAgain,
                    onConfirm: {
                        if dontAskAgain { skipConfirmation = true }
                        confirmed = recipe
                        confirming = nil
                    },
                    onCancel: { confirming = nil }
                )
            }
    }

    private func finishConfirmedDelete() {
        dontAskAgain = false
        guard let recipe = confirmed else { return }
        confirmed = nil
        delete(recipe)
    }

    private func delete(_ recipe: RecipeModel) {
        withAnimation {
            recipeStore.delete(id: recipe.id)
        }
        HapticManager.shared.success()
        onDeleted(recipe)
    }
}

extension View {
    /// Attaches the shared delete flow; set `pending` to a recipe to request its deletion.
    func recipeDeleteFlow(pending: Binding<RecipeModel?>,
                          onDeleted: @escaping (RecipeModel) -> Void = { _ in }) -> some View {
        modifier(RecipeDeleteFlowModifier(pending: pending, onDeleted: onDeleted))
    }
}
