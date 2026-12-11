import SwiftUI

/// Profile's Milestones (mock-up 2FPMfiXgDWo9DbvTkiDbLo): the latest three — first cook, meals, weeks in a row — in one
/// grouped card, British dates; "See all" opens every milestone. Badges aren't repeated here; they're the medals.
struct MilestonesSection: View {
    let moments: [StoryMoment]
    let onSeeAll: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.spacing8) {
            ProfileSectionHeader(title: "Milestones",
                                 action: moments.count > CookingStory.previewCount ? "See all" : nil,
                                 actionIdentifier: "story.showAll",
                                 actionLabel: "See all milestones, \(moments.count)",
                                 onAction: onSeeAll)
            MilestoneList(moments: Array(moments.prefix(CookingStory.previewCount)))
                .groupedCard()
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("story.card")
        }
    }
}

/// Profile › Milestones › See all: every milestone, newest first.
struct MilestonesView: View {
    let moments: [StoryMoment]

    var body: some View {
        ZStack {
            AppTheme.groupedBackground.ignoresSafeArea()
            ScrollView {
                MilestoneList(moments: moments)
                    .groupedCard()
                    .padding(.top, AppTheme.spacing8)
                    .padding(.horizontal, AppTheme.cardHorizontalPadding)
                    .padding(.bottom, AppTheme.spacing40)
            }
        }
        .navigationTitle("Milestones")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(AppTheme.groupedBackground, for: .navigationBar)
    }
}

/// Milestone rows as a grouped list: icon, title, the day it happened ("23 Nov"), a hairline between rows.
private struct MilestoneList: View {
    let moments: [StoryMoment]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(moments.enumerated()), id: \.element.id) { index, moment in
                if index > 0 {
                    Divider().padding(.leading, AppTheme.spacing16 + MilestoneRow.iconSize + AppTheme.spacing12)
                }
                MilestoneRow(moment: moment)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct MilestoneRow: View {
    static let iconSize: CGFloat = 30

    let moment: StoryMoment

    var body: some View {
        HStack(spacing: AppTheme.spacing12) {
            IconBadge(systemName: moment.icon, tint: AppTheme.accentColor, diameter: Self.iconSize)
            VStack(alignment: .leading, spacing: AppTheme.spacing2) {
                Text(moment.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(BritishDate.day(moment.date))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .frame(minHeight: AppTheme.height44)
        .padding(.horizontal, AppTheme.spacing16)
        .padding(.vertical, AppTheme.spacing8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(moment.title)
        .accessibilityValue(BritishDate.spoken(moment.date))
        .accessibilityIdentifier("story.row.\(moment.id)")
    }
}
