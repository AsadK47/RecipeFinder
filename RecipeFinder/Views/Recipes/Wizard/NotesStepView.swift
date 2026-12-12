import SwiftUI

private let tagSuggestions = [
    "Quick", "Comfort Food", "Spicy", "Budget Friendly", "Family Friendly",
    "Date Night", "Batch Cook", "Healthy", "Sunday Roast", "Meal Prep",
    "Vegetarian", "Vegan", "Gluten Free", "Freezer Friendly"
]

/// Notes section of the recipe editor: tags and free-form notes (cuisine lives in Details, beside category).
struct NotesStepView: View {
    @Binding var notes: String
    @Binding var tags: [String]
    let hasPrefilledNotes: Bool

    @State private var tagInput: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.spacing24) {
            WizardCard {
                tagsSection
                    .padding()
            }

            WizardCard {
                VStack(alignment: .leading, spacing: AppTheme.spacing24) {
                    if hasPrefilledNotes && !notes.isEmpty {
                        HStack {
                            Image(systemName: "info.circle.fill")
                                .foregroundStyle(.blue)
                            Text("Pre-filled notes from recipe")
                                .font(.caption)
                                .adaptiveSecondaryForeground()
                            Spacer()
                        }
                        .padding(.bottom, AppTheme.spacing8)
                    }

                    ZStack(alignment: .topLeading) {
                        if notes.isEmpty {
                            VStack(alignment: .leading, spacing: AppTheme.spacing4) {
                                Text("Add your notes here…")
                                    .foregroundStyle(.secondary.opacity(AppTheme.glassLightOpacity))
                                    .padding(.horizontal, AppTheme.spacing4)
                                    .padding(.vertical, AppTheme.spacing8)

                                ForEach(["Try adding:", "• Substitution ideas", "• Storage tips", "• Serving suggestions"], id: \.self) { hint in
                                    Text(hint)
                                        .font(.caption)
                                        .foregroundStyle(.secondary.opacity(AppTheme.lowEmphasisOpacity))
                                        .padding(.horizontal, AppTheme.spacing4)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .allowsHitTesting(false)
                        }

                        TextField("", text: $notes, axis: .vertical)
                            .textFieldStyle(.plain)
                            .lineLimit(8...15)
                            .padding(AppTheme.spacing4)
                    }
                    .appInputField()

                    VStack(alignment: .leading, spacing: AppTheme.spacing8) {
                        Text("Quick Add:")
                            .font(.caption)
                            .adaptiveSecondaryForeground()

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: AppTheme.spacing8) {
                                quickNoteButton(icon: "leaf.fill", text: "Make it healthier", template: "💚 Healthier Option:\n• ")
                                quickNoteButton(icon: "carrot.fill", text: "Make it vegan", template: "🌱 Vegan Version:\n• ")
                                quickNoteButton(icon: "clock.fill", text: "Save time", template: "⏰ Time-Saving Tip:\n• ")
                                quickNoteButton(icon: "arrow.triangle.swap", text: "Substitutions", template: "🔄 Substitutions:\n• ")
                                quickNoteButton(icon: "snowflake", text: "Storage", template: "❄️ Storage:\n• ")
                                quickNoteButton(icon: "star.fill", text: "Pro tip", template: "✨ Pro Tip:\n• ")
                            }
                        }
                    }
                }
                .padding()
            }
        }
    }

    private func quickNoteButton(icon: String, text: String, template: String) -> some View {
        SuggestionChip(text, icon: icon) {
            if !notes.isEmpty {
                notes += "\n\n"
            }
            notes += template
        }
    }

    @ViewBuilder
    private var tagsSection: some View {
        let shownTags = RecipeTagList.shown(tags)
        VStack(alignment: .leading, spacing: AppTheme.spacing12) {
            Text("Tags")
                .font(.headline)

            Text("Add searchable tags to organise and filter this recipe. (Optional)")
                .font(.caption)
                .adaptiveSecondaryForeground()

            if !shownTags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: AppTheme.spacing8) {
                        ForEach(shownTags, id: \.self) { tag in
                            HStack(spacing: AppTheme.spacing4) {
                                Text(tag)
                                    .font(.caption)
                                    .fontWeight(.medium)
                                Button(action: {
                                    HapticManager.shared.light()
                                    tags = RecipeTagList.removing(tag, from: tags)
                                }) {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 10, weight: .bold))
                                }
                                .accessibilityLabel("Remove \(tag) tag")
                            }
                            .padding(.horizontal, AppTheme.spacing10)
                            .padding(.vertical, AppTheme.spacing6)
                            .background(Color.accentColor.opacity(0.15))
                            .cornerRadius(AppTheme.cornerRadius16)
                        }
                    }
                }
            }

            HStack(spacing: AppTheme.spacing8) {
                TextField("Add a tag…", text: $tagInput)
                    .textFieldStyle(.plain)
                    .appInputField()
                    .onSubmit { addTag() }

                Button("Add", action: addTag)
                    .disabled(tagInput.isBlank)
            }

            VStack(alignment: .leading, spacing: AppTheme.spacing8) {
                Text("Suggestions:")
                    .font(.caption)
                    .adaptiveSecondaryForeground()

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: AppTheme.spacing8) {
                        ForEach(RecipeTagList.suggestions(tagSuggestions, excluding: tags), id: \.self) { suggestion in
                            SuggestionChip(suggestion) { tags.append(suggestion) }
                        }
                    }
                }
            }
        }
    }

    private func addTag() {
        guard let added = RecipeTagList.adding(tagInput, to: tags) else { return }
        HapticManager.shared.light()
        tags = added
        tagInput = ""
    }
}

/// One tappable suggestion pill (cuisine, tag or note template): light haptic, then the action.
struct SuggestionChip: View {
    let text: String
    let icon: String?
    let action: () -> Void

    init(_ text: String, icon: String? = nil, action: @escaping () -> Void) {
        self.text = text
        self.icon = icon
        self.action = action
    }

    var body: some View {
        Button {
            HapticManager.shared.light()
            action()
        } label: {
            HStack(spacing: AppTheme.spacing4) {
                if let icon { Image(systemName: icon) }
                Text(text)
            }
            .font(.caption)
            .padding(.horizontal, AppTheme.spacing12)
            .padding(.vertical, AppTheme.spacing6)
            .background(AppTheme.secondaryBackground)
            .cornerRadius(AppTheme.cornerRadius16)
        }
        .buttonStyle(.plain)
    }
}
