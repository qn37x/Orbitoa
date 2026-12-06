import SwiftUI

/// Neuroinclusive micro-guides directory with category filtering and read progress tracking.
public struct LearnHubView: View {
    @AppStorage("tiimo.learn.readLessonIDs") private var readLessonIDsRaw = ""
    @State private var selectedCategory: LearnTopicCategory?

    public let onSelectLesson: ((UUID) -> Void)?

    public init(onSelectLesson: ((UUID) -> Void)? = nil) {
        self.onSelectLesson = onSelectLesson
    }

    private var readLessonIDs: Set<UUID> {
        LearnReadProgressCodec.decodeIDs(from: readLessonIDsRaw)
    }

    private var filteredLessons: [LearnLesson] {
        LearnCatalog.lessons(in: selectedCategory)
    }

    private var readFraction: Double {
        let total = LearnCatalog.allLessons.count
        guard total > 0 else { return 0.0 }
        let completed = LearnCatalog.allLessons.filter { readLessonIDs.contains($0.id) }.count
        return Double(completed) / Double(total)
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TiimoSpacing.lg) {
                headerCard
                categoryFilterRow
                lessonListSection
            }
            .padding(TiimoSpacing.md)
        }
        .background(TiimoColor.canvas.ignoresSafeArea())
        .navigationTitle("Learn Hub")
    }

    private var headerCard: some View {
        let readCount = LearnCatalog.allLessons.filter { readLessonIDs.contains($0.id) }.count
        let totalCount = LearnCatalog.allLessons.count

        return VStack(alignment: .leading, spacing: TiimoSpacing.sm) {
            Text("NEUROINCLUSIVE GUIDES")
                .font(TiimoTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(TiimoColor.periwinkleAccent)

            Text("Gentle tools for your brain")
                .font(TiimoTypography.editorialHeadline)
                .foregroundStyle(TiimoColor.primaryInk)

            Text("Bite-sized, research-informed guides you can read in three minutes.")
                .font(TiimoTypography.cardSubtitle)
                .foregroundStyle(TiimoColor.secondaryInk)

            HStack {
                Text("Reading progress")
                    .font(TiimoTypography.caption)
                    .foregroundStyle(TiimoColor.secondaryInk)
                Spacer()
                Text("\(readCount) of \(totalCount) read")
                    .font(TiimoTypography.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(TiimoColor.primaryInk)
            }
            .padding(.top, TiimoSpacing.xxs)

            TiimoProgressTrack(progress: readFraction)
        }
        .padding(TiimoSpacing.md)
        .tiimoCardStyle()
    }

    private var categoryFilterRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: TiimoSpacing.xs) {
                categoryChip(title: "All", isSelected: selectedCategory == nil) {
                    selectedCategory = nil
                }

                ForEach(LearnTopicCategory.allCases) { category in
                    categoryChip(
                        title: category.displayTitle,
                        isSelected: selectedCategory == category
                    ) {
                        selectedCategory = category
                    }
                }
            }
            .padding(.vertical, TiimoSpacing.xxs)
        }
    }

    private func categoryChip(
        title: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(TiimoTypography.caption)
                .fontWeight(isSelected ? .bold : .medium)
                .foregroundStyle(isSelected ? TiimoColor.invertedInk : TiimoColor.primaryInk)
                .padding(.horizontal, TiimoSpacing.md)
                .frame(minHeight: 44)
                .background(
                    isSelected ? TiimoColor.periwinkleAccent : TiimoColor.elevatedSurface,
                    in: Capsule()
                )
                .overlay(
                    Capsule()
                        .strokeBorder(
                            isSelected ? TiimoColor.periwinkleAccent : TiimoColor.divider,
                            lineWidth: 1
                        )
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title) category filter")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private var lessonListSection: some View {
        VStack(spacing: TiimoSpacing.sm) {
            ForEach(filteredLessons) { lesson in
                if let onSelectLesson {
                    Button {
                        onSelectLesson(lesson.id)
                    } label: {
                        lessonRowContent(lesson)
                    }
                    .buttonStyle(.plain)
                } else {
                    NavigationLink {
                        LearnArticleDetailView(lesson: lesson)
                    } label: {
                        lessonRowContent(lesson)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func lessonRowContent(_ lesson: LearnLesson) -> some View {
        let isRead = readLessonIDs.contains(lesson.id)
        return HStack(alignment: .top, spacing: TiimoSpacing.md) {
            TiimoIconBadge(icon: lesson.emoji, color: lesson.badgeColor, size: 48)

            VStack(alignment: .leading, spacing: TiimoSpacing.xxs) {
                HStack(spacing: TiimoSpacing.xs) {
                    Text(lesson.category.displayTitle.uppercased())
                        .font(TiimoTypography.sectionPill)
                        .foregroundStyle(TiimoColor.periwinkleAccent)

                    Text("• \(lesson.readMinutes) min")
                        .font(TiimoTypography.caption)
                        .foregroundStyle(TiimoColor.tertiaryInk)

                    Spacer()

                    if isRead {
                        Label("Read", systemImage: "checkmark.circle.fill")
                            .font(TiimoTypography.caption)
                            .foregroundStyle(TiimoColor.success)
                    }
                }

                Text(lesson.title)
                    .font(TiimoTypography.cardTitle)
                    .foregroundStyle(TiimoColor.primaryInk)
                    .multilineTextAlignment(.leading)

                Text(lesson.subtitle)
                    .font(TiimoTypography.cardSubtitle)
                    .foregroundStyle(TiimoColor.secondaryInk)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
        }
        .padding(TiimoSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tiimoCardStyle()
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens \(lesson.title) guide")
    }
}

/// Editorial micro-guide reader with takeaways and persistent read-completion state.
public struct LearnArticleDetailView: View {
    @AppStorage("tiimo.learn.readLessonIDs") private var readLessonIDsRaw = ""

    private let lesson: LearnLesson?

    public init(lesson: LearnLesson) {
        self.lesson = lesson
    }

    public init(lessonID: UUID) {
        self.lesson = LearnCatalog.lesson(for: lessonID)
    }

    private var readLessonIDs: Set<UUID> {
        LearnReadProgressCodec.decodeIDs(from: readLessonIDsRaw)
    }

    public var body: some View {
        ScrollView {
            if let lesson {
                articleContent(for: lesson)
            } else {
                missingLessonView
            }
        }
        .background(TiimoColor.canvas.ignoresSafeArea())
        .navigationTitle(lesson?.category.displayTitle ?? "Guide")
    }

    private func articleContent(for lesson: LearnLesson) -> some View {
        let isRead = readLessonIDs.contains(lesson.id)

        return VStack(alignment: .leading, spacing: TiimoSpacing.lg) {
            HStack(spacing: TiimoSpacing.sm) {
                TiimoIconBadge(icon: lesson.emoji, color: lesson.badgeColor, size: 52)

                VStack(alignment: .leading, spacing: TiimoSpacing.xxs) {
                    Text(lesson.category.displayTitle.uppercased())
                        .font(TiimoTypography.sectionPill)
                        .tracking(0.8)
                        .foregroundStyle(TiimoColor.periwinkleAccent)

                    Text("\(lesson.readMinutes) min gentle read")
                        .font(TiimoTypography.caption)
                        .foregroundStyle(TiimoColor.secondaryInk)
                }

                Spacer()
            }

            Text(lesson.title)
                .font(TiimoTypography.displayTitle)
                .foregroundStyle(TiimoColor.primaryInk)

            Text(lesson.subtitle)
                .font(TiimoTypography.cardSubtitle)
                .foregroundStyle(TiimoColor.secondaryInk)

            takeawaysCard(lesson.takeaways)

            VStack(alignment: .leading, spacing: TiimoSpacing.md) {
                ForEach(Array(lesson.bodyParagraphs.enumerated()), id: \.offset) { _, paragraph in
                    Text(paragraph)
                        .font(.body)
                        .lineSpacing(5)
                        .foregroundStyle(TiimoColor.primaryInk)
                }
            }
            .padding(TiimoSpacing.md)
            .tiimoCardStyle()

            readToggleButton(for: lesson, isRead: isRead)
        }
        .padding(TiimoSpacing.md)
    }

    private func takeawaysCard(_ takeaways: [String]) -> some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.sm) {
            Text("Key takeaways")
                .font(TiimoTypography.cardTitle)
                .foregroundStyle(TiimoColor.primaryInk)

            ForEach(Array(takeaways.enumerated()), id: \.offset) { _, item in
                HStack(alignment: .top, spacing: TiimoSpacing.xs) {
                    Image(systemName: "sparkle")
                        .font(.system(.caption, weight: .bold))
                        .foregroundStyle(TiimoColor.periwinkleAccent)
                        .padding(.top, 3)
                        .accessibilityHidden(true)

                    Text(item)
                        .font(TiimoTypography.cardSubtitle)
                        .foregroundStyle(TiimoColor.primaryInk)
                }
            }
        }
        .padding(TiimoSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            TiimoColor.lavenderSurface,
            in: RoundedRectangle(cornerRadius: TiimoRadius.card, style: .continuous)
        )
    }

    @ViewBuilder
    private func readToggleButton(for lesson: LearnLesson, isRead: Bool) -> some View {
        if isRead {
            TiimoSecondaryButton(
                title: "Marked as read",
                leadingSystemImage: "checkmark.circle.fill"
            ) {
                toggleReadStatus(for: lesson.id)
            }
        } else {
            TiimoPrimaryButton(
                title: "Mark guide as read",
                trailingSystemImage: "checkmark"
            ) {
                toggleReadStatus(for: lesson.id)
            }
        }
    }

    private var missingLessonView: some View {
        VStack(spacing: TiimoSpacing.md) {
            TiimoOrbMascotView(mood: .thinking, size: 64)
            Text("Guide not found")
                .font(TiimoTypography.editorialHeadline)
                .foregroundStyle(TiimoColor.primaryInk)
            Text("This micro-guide may have been moved. Try browsing the Learn Hub.")
                .font(TiimoTypography.cardSubtitle)
                .foregroundStyle(TiimoColor.secondaryInk)
                .multilineTextAlignment(.center)
        }
        .padding(TiimoSpacing.xl)
        .frame(maxWidth: .infinity)
    }

    private func toggleReadStatus(for lessonID: UUID) {
        var updated = readLessonIDs
        if updated.contains(lessonID) {
            updated.remove(lessonID)
        } else {
            updated.insert(lessonID)
        }
        readLessonIDsRaw = LearnReadProgressCodec.encodeIDs(updated)
    }
}
