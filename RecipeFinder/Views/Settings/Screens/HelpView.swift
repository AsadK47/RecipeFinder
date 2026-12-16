import SwiftUI

/// App tour, usage guides, contact options, and FAQs.
struct HelpView: View {
    @State private var showOnboarding = false

    var body: some View {
        SettingsScreen("Help & support") {
            SettingsCard {
                Button(action: {
                    showOnboarding = true
                    HapticManager.shared.light()
                }) {
                    SettingsRow(icon: "play.circle.fill", title: "Take the app tour", subtitle: "Learn how to use RecipeFinder")
                        .padding(AppTheme.spacing20)
                }
                .buttonStyle(PlainButtonStyle())
            }

            VStack(spacing: AppTheme.spacing8) {
                SettingsSectionHeader(title: "Getting started")

                SettingsCard {
                    VStack(alignment: .leading, spacing: AppTheme.spacing24) {
                        HelpItem(
                            icon: "magnifyingglass",
                            title: "Finding Recipes",
                            description: "Search by name, or tap Filter beside the search field to sort and to filter by ingredient, category, cuisine, collection and more."
                        )

                        HelpItem(
                            icon: "heart.fill",
                            title: "Saving favourites",
                            description: "Tap the heart icon on any recipe to add it to your favourites for quick access later."
                        )

                        HelpItem(
                            icon: "calendar",
                            title: "Meal planning",
                            description: "Plan shows your week as a row of days: pick one to see its meals, and tap Pick dinner or Add to plan one. Hold a meal to repeat it weekly or set a reminder, or to move a dinner. Fill the week for me opens Plan my week, which suggests a dinner for each free night."
                        )

                        HelpItem(
                            icon: "refrigerator",
                            title: "Managing your kitchen",
                            description: "Groceries → At home holds what you have on hand, so Discover can suggest recipes that use what you have."
                        )

                        HelpItem(
                            icon: "cart",
                            title: "Groceries",
                            description: "Build your groceries from recipes or add items manually. Check them off as you shop!"
                        )

                        HelpItem(
                            icon: "timer",
                            title: "Cooking timers",
                            description: "Start a timer at the top of a recipe's Instructions. It stays in sight in cooking mode, and a tap pauses it, adds a minute or stops it."
                        )

                        HelpItem(
                            icon: "note.text",
                            title: "Recipe notes",
                            description: "Add personal notes, modifications, and ratings to any recipe to remember what worked."
                        )
                    }
                    .padding(AppTheme.spacing20)
                }
            }

            VStack(spacing: AppTheme.spacing8) {
                SettingsSectionHeader(title: "Gestures")

                SettingsCard {
                    VStack(alignment: .leading, spacing: AppTheme.spacing24) {
                        HelpItem(
                            icon: "checkmark.circle",
                            title: "Check off ingredients",
                            description: "Tap an ingredient to tick it off — it moves into Got it. Hold it to edit its amount."
                        )

                        HelpItem(
                            icon: "frying.pan",
                            title: "Cook mode",
                            description: "Open a recipe and tap Cook under its title for a big, glanceable step-by-step layout."
                        )

                        HelpItem(
                            icon: "photo.on.rectangle",
                            title: "Dish photos",
                            description: "Add a photo after cooking, then tap any recipe photo to view it full-screen — swipe between photos and pinch to zoom."
                        )
                    }
                    .padding(AppTheme.spacing20)
                }
            }

            VStack(spacing: AppTheme.spacing8) {
                SettingsSectionHeader(title: "Tips & tricks")

                SettingsCard {
                    VStack(alignment: .leading, spacing: AppTheme.spacing24) {
                        HelpItem(
                            icon: "square.and.arrow.up",
                            title: "Sharing Recipes",
                            description: "Open a recipe's ⋯ menu and tap Share to send it as text or a recipe file, or Print for a paper copy."
                        )

                        HelpItem(
                            icon: "paintpalette",
                            title: "Customise appearance",
                            description: "Pick a colour theme, from Tomato to Raspberry, and choose System, Light or Dark in Settings > Appearance & theme."
                        )

                        HelpItem(
                            icon: "star",
                            title: "Smart filters",
                            description: "Tap Filter beside the search field in Recipes to filter by difficulty, total time, diet, category, and more."
                        )

                        HelpItem(
                            icon: "link",
                            title: "Import Recipes",
                            description: "Tap + in Recipes to paste a link, search the web, scan a photo or PDF, or bring recipes from another app."
                        )
                    }
                    .padding(AppTheme.spacing20)
                }
            }

            SettingsSection(title: "Contact support", items: [
                .init(
                    row: SettingsRow(icon: "envelope.fill", title: "Email support", subtitle: "recipefinderuk@gmail.com", accessory: .externalLink),
                    action: {
                        if let url = URL(string: "mailto:recipefinderuk@gmail.com?subject=RecipeFinder%20Support") {
                            UIApplication.shared.open(url)
                        }
                    }
                ),
                .init(
                    row: SettingsRow(icon: "globe", title: "Visit website", subtitle: "recipefinder.uk", accessory: .externalLink),
                    action: {
                        if let url = URL(string: "https://recipefinder.uk") {
                            UIApplication.shared.open(url)
                        }
                    }
                )
            ])

            VStack(spacing: AppTheme.spacing8) {
                SettingsSectionHeader(title: "Frequently asked questions")

                SettingsCard {
                    VStack(alignment: .leading, spacing: AppTheme.spacing24) {
                        FAQItem(
                            question: "Is RecipeFinder free to use?",
                            answer: "Yes! RecipeFinder is free to download and use."
                        )

                        FAQItem(
                            question: "Does the app work offline?",
                            answer: "Yes. Your saved recipes and data are accessible offline."
                        )

                        FAQItem(
                            question: "Can I import my own recipes?",
                            answer: "Absolutely! Tap + in Recipes to paste a link, scan a photo or PDF, bring your collection from another app, or write your own."
                        )

                        FAQItem(
                            question: "How do I back up my data?",
                            answer: "Your data is automatically saved. You can also export a backup from Settings > iCloud & data > Backup & restore."
                        )

                        FAQItem(
                            question: "Can I get a deleted recipe back?",
                            answer: "Yes. Deleted recipes and their photos wait in Settings > iCloud & data > Recently deleted for at least 30 days, where you can restore them or delete them straight away. With iCloud sync on, this works across your devices."
                        )

                        FAQItem(
                            question: "Can I share recipes with friends?",
                            answer: "Yes! Open a recipe's ⋯ menu and tap Share to send it as text or a recipe file through any app."
                        )

                        FAQItem(
                            question: "How do I change the app theme?",
                            answer: "Go to Settings > Appearance & theme and tap a colour — each one tints the whole app, in Light and Dark."
                        )

                        FAQItem(
                            question: "Is my data private and secure?",
                            answer: "Yes. See our Privacy Policy for full details on how we handle your information."
                        )

                        FAQItem(
                            question: "How do I delete my data?",
                            answer: "Go to Settings > iCloud & data > Reset, then Reset to default. This clears your recipes, lists, plans, photos, history and settings from the app (your iCloud sync choice is kept), and with iCloud sync on, from every device signed in to your iCloud. It can't be undone. Safety copies made before app updates stay on this device until you uninstall; the Privacy Policy has the details."
                        )
                    }
                    .padding(AppTheme.spacing20)
                }
            }
        }
        .fullScreenCover(isPresented: $showOnboarding) {
            OnboardingView()
        }
    }
}

struct HelpItem: View {
    let icon: String
    let title: String
    let description: String


    var body: some View {
        HStack(alignment: .top, spacing: AppTheme.spacing16) {
            Image(systemName: icon)
                .font(.title3)
                .adaptiveForegroundColor()
                .frame(width: AppTheme.width30)

            VStack(alignment: .leading, spacing: AppTheme.spacing4) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .adaptiveForegroundColor()

                Text(description)
                    .font(.caption)
                    .adaptiveSecondaryForeground()
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct FAQItem: View {
    let question: String
    let answer: String

    @State private var isExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.spacing12) {
            Button(action: {
                withAnimation(.appSpring) {
                    isExpanded.toggle()
                }
                HapticManager.shared.light()
            }) {
                HStack(alignment: .top, spacing: AppTheme.spacing12) {
                    Image(systemName: isExpanded ? "chevron.down.circle.fill" : "chevron.right.circle.fill")
                        .font(.title3)
                        .foregroundStyle(AppTheme.accentColor)
                        .frame(width: AppTheme.width30)

                    Text(question)
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .adaptiveForegroundColor()
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .buttonStyle(PlainButtonStyle())

            if isExpanded {
                Text(answer)
                    .font(.caption)
                    .adaptiveSecondaryForeground()
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, AppTheme.spacing42)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }
}

#Preview {
    NavigationStack {
        HelpView()
    }
}
