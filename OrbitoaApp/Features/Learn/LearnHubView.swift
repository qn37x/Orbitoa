import SwiftUI

/// Neuroinclusive micro-guides directory with category filtering and read progress tracking.
public struct LearnHubView: View {
    @AppStorage("orbitoa.learn.readLessonIDs") private var readLessonIDsRaw = ""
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
            VStack(alignment: .leading, spacing: OrbitoaSpacing.lg) {
                headerCard
                categoryFilterRow
                lessonListSection
            }
            .padding(OrbitoaSpacing.md)
        }
        .background(OrbitoaColor.canvas.ignoresSafeArea())
        .navigationTitle("Learn Hub")
    }

    private var headerCard: some View {
        let readCount = LearnCatalog.allLessons.filter { readLessonIDs.contains($0.id) }.count
        let totalCount = LearnCatalog.allLessons.count

        return VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            Text("NEUROINCLUSIVE GUIDES")
                .font(OrbitoaTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(OrbitoaColor.periwinkleAccent)

            Text("Gentle tools for your brain")
                .font(OrbitoaTypography.editorialHeadline)
                .foregroundStyle(OrbitoaColor.primaryInk)

            Text("Bite-sized, research-informed guides you can read in three minutes.")
                .font(OrbitoaTypography.cardSubtitle)
                .foregroundStyle(OrbitoaColor.secondaryInk)

            HStack {
                Text("Reading progress")
                    .font(OrbitoaTypography.caption)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
                Spacer()
                Text("\(readCount) of \(totalCount) read")
                    .font(OrbitoaTypography.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(OrbitoaColor.primaryInk)
            }
            .padding(.top, OrbitoaSpacing.xxs)

            OrbitoaProgressTrack(progress: readFraction)
        }
        .padding(OrbitoaSpacing.md)
        .orbitoaCardStyle()
    }

    private var categoryFilterRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: OrbitoaSpacing.xs) {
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
            .padding(.vertical, OrbitoaSpacing.xxs)
        }
    }

    private func categoryChip(
        title: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(OrbitoaTypography.caption)
                .fontWeight(isSelected ? .bold : .medium)
                .foregroundStyle(isSelected ? OrbitoaColor.invertedInk : OrbitoaColor.primaryInk)
                .padding(.horizontal, OrbitoaSpacing.md)
                .frame(minHeight: 44)
                .background(
                    isSelected ? OrbitoaColor.periwinkleAccent : OrbitoaColor.elevatedSurface,
                    in: Capsule()
                )
                .overlay(
                    Capsule()
                        .strokeBorder(
                            isSelected ? OrbitoaColor.periwinkleAccent : OrbitoaColor.divider,
                            lineWidth: 1
                        )
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title) category filter")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private var lessonListSection: some View {
        VStack(spacing: OrbitoaSpacing.sm) {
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
        return HStack(alignment: .top, spacing: OrbitoaSpacing.md) {
            OrbitoaIconBadge(icon: lesson.emoji, color: lesson.badgeColor, size: 48)

            VStack(alignment: .leading, spacing: OrbitoaSpacing.xxs) {
                HStack(spacing: OrbitoaSpacing.xs) {
                    Text(lesson.category.displayTitle.uppercased())
                        .font(OrbitoaTypography.sectionPill)
                        .foregroundStyle(OrbitoaColor.periwinkleAccent)

                    Text("• \(lesson.readMinutes) min")
                        .font(OrbitoaTypography.caption)
                        .foregroundStyle(OrbitoaColor.tertiaryInk)

                    Spacer()

                    if isRead {
                        Label("Read", systemImage: "checkmark.circle.fill")
                            .font(OrbitoaTypography.caption)
                            .foregroundStyle(OrbitoaColor.success)
                    }
                }

                Text(lesson.title)
                    .font(OrbitoaTypography.cardTitle)
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .multilineTextAlignment(.leading)

                Text(lesson.subtitle)
                    .font(OrbitoaTypography.cardSubtitle)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
        }
        .padding(OrbitoaSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .orbitoaCardStyle()
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens \(lesson.title) guide")
    }
}

/// Editorial micro-guide reader with takeaways and persistent read-completion state.
public struct LearnArticleDetailView: View {
    @AppStorage("orbitoa.learn.readLessonIDs") private var readLessonIDsRaw = ""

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
        .background(OrbitoaColor.canvas.ignoresSafeArea())
        .navigationTitle(lesson?.category.displayTitle ?? "Guide")
    }

    private func articleContent(for lesson: LearnLesson) -> some View {
        let isRead = readLessonIDs.contains(lesson.id)

        return VStack(alignment: .leading, spacing: OrbitoaSpacing.lg) {
            HStack(spacing: OrbitoaSpacing.sm) {
                OrbitoaIconBadge(icon: lesson.emoji, color: lesson.badgeColor, size: 52)

                VStack(alignment: .leading, spacing: OrbitoaSpacing.xxs) {
                    Text(lesson.category.displayTitle.uppercased())
                        .font(OrbitoaTypography.sectionPill)
                        .tracking(0.8)
                        .foregroundStyle(OrbitoaColor.periwinkleAccent)

                    Text("\(lesson.readMinutes) min gentle read")
                        .font(OrbitoaTypography.caption)
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                }

                Spacer()
            }

            Text(lesson.title)
                .font(OrbitoaTypography.displayTitle)
                .foregroundStyle(OrbitoaColor.primaryInk)

            Text(lesson.subtitle)
                .font(OrbitoaTypography.cardSubtitle)
                .foregroundStyle(OrbitoaColor.secondaryInk)

            takeawaysCard(lesson.takeaways)

            VStack(alignment: .leading, spacing: OrbitoaSpacing.md) {
                ForEach(Array(lesson.bodyParagraphs.enumerated()), id: \.offset) { _, paragraph in
                    Text(paragraph)
                        .font(.body)
                        .lineSpacing(5)
                        .foregroundStyle(OrbitoaColor.primaryInk)
                }
            }
            .padding(OrbitoaSpacing.md)
            .orbitoaCardStyle()

            readToggleButton(for: lesson, isRead: isRead)
        }
        .padding(OrbitoaSpacing.md)
    }

    private func takeawaysCard(_ takeaways: [String]) -> some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            Text("Key takeaways")
                .font(OrbitoaTypography.cardTitle)
                .foregroundStyle(OrbitoaColor.primaryInk)

            ForEach(Array(takeaways.enumerated()), id: \.offset) { _, item in
                HStack(alignment: .top, spacing: OrbitoaSpacing.xs) {
                    Image(systemName: "sparkle")
                        .font(.system(.caption, weight: .bold))
                        .foregroundStyle(OrbitoaColor.periwinkleAccent)
                        .padding(.top, 3)
                        .accessibilityHidden(true)

                    Text(item)
                        .font(OrbitoaTypography.cardSubtitle)
                        .foregroundStyle(OrbitoaColor.primaryInk)
                }
            }
        }
        .padding(OrbitoaSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            OrbitoaColor.lavenderSurface,
            in: RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
        )
    }

    @ViewBuilder
    private func readToggleButton(for lesson: LearnLesson, isRead: Bool) -> some View {
        if isRead {
            OrbitoaSecondaryButton(
                title: "Marked as read",
                leadingSystemImage: "checkmark.circle.fill"
            ) {
                toggleReadStatus(for: lesson.id)
            }
        } else {
            OrbitoaPrimaryButton(
                title: "Mark guide as read",
                trailingSystemImage: "checkmark"
            ) {
                toggleReadStatus(for: lesson.id)
            }
        }
    }

    private var missingLessonView: some View {
        VStack(spacing: OrbitoaSpacing.md) {
            OrbitoaOrbMascotView(mood: .thinking, size: 64)
            Text("Guide not found")
                .font(OrbitoaTypography.editorialHeadline)
                .foregroundStyle(OrbitoaColor.primaryInk)
            Text("This micro-guide may have been moved. Try browsing the Learn Hub.")
                .font(OrbitoaTypography.cardSubtitle)
                .foregroundStyle(OrbitoaColor.secondaryInk)
                .multilineTextAlignment(.center)
        }
        .padding(OrbitoaSpacing.xl)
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
