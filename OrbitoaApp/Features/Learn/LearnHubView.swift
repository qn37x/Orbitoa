import SwiftUI

/// Neuroinclusive micro-guides directory with category filtering and read progress tracking.
public struct LearnHubView: View {
    @AppStorage("yolloa.learn.readLessonIDs") private var readLessonIDsRaw = ""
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
            VStack(alignment: .leading, spacing: YolloaSpacing.lg) {
                headerCard
                categoryFilterRow
                lessonListSection
            }
            .padding(YolloaSpacing.md)
        }
        .background(YolloaColor.canvas.ignoresSafeArea())
        .navigationTitle("Learn Hub")
    }

    private var headerCard: some View {
        let readCount = LearnCatalog.allLessons.filter { readLessonIDs.contains($0.id) }.count
        let totalCount = LearnCatalog.allLessons.count

        return VStack(alignment: .leading, spacing: YolloaSpacing.sm) {
            Text("NEUROINCLUSIVE GUIDES")
                .font(YolloaTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(YolloaColor.periwinkleAccent)

            Text("Gentle tools for your brain")
                .font(YolloaTypography.editorialHeadline)
                .foregroundStyle(YolloaColor.primaryInk)

            Text("Bite-sized, research-informed guides you can read in three minutes.")
                .font(YolloaTypography.cardSubtitle)
                .foregroundStyle(YolloaColor.secondaryInk)

            HStack {
                Text("Reading progress")
                    .font(YolloaTypography.caption)
                    .foregroundStyle(YolloaColor.secondaryInk)
                Spacer()
                Text("\(readCount) of \(totalCount) read")
                    .font(YolloaTypography.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(YolloaColor.primaryInk)
            }
            .padding(.top, YolloaSpacing.xxs)

            YolloaProgressTrack(progress: readFraction)
        }
        .padding(YolloaSpacing.md)
        .yolloaCardStyle()
    }

    private var categoryFilterRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: YolloaSpacing.xs) {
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
            .padding(.vertical, YolloaSpacing.xxs)
        }
    }

    private func categoryChip(
        title: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(YolloaTypography.caption)
                .fontWeight(isSelected ? .bold : .medium)
                .foregroundStyle(isSelected ? YolloaColor.invertedInk : YolloaColor.primaryInk)
                .padding(.horizontal, YolloaSpacing.md)
                .frame(minHeight: 44)
                .background(
                    isSelected ? YolloaColor.periwinkleAccent : YolloaColor.elevatedSurface,
                    in: Capsule()
                )
                .overlay(
                    Capsule()
                        .strokeBorder(
                            isSelected ? YolloaColor.periwinkleAccent : YolloaColor.divider,
                            lineWidth: 1
                        )
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title) category filter")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private var lessonListSection: some View {
        VStack(spacing: YolloaSpacing.sm) {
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
        return HStack(alignment: .top, spacing: YolloaSpacing.md) {
            YolloaIconBadge(icon: lesson.emoji, color: lesson.badgeColor, size: 48)

            VStack(alignment: .leading, spacing: YolloaSpacing.xxs) {
                HStack(spacing: YolloaSpacing.xs) {
                    Text(lesson.category.displayTitle.uppercased())
                        .font(YolloaTypography.sectionPill)
                        .foregroundStyle(YolloaColor.periwinkleAccent)

                    Text("• \(lesson.readMinutes) min")
                        .font(YolloaTypography.caption)
                        .foregroundStyle(YolloaColor.tertiaryInk)

                    Spacer()

                    if isRead {
                        Label("Read", systemImage: "checkmark.circle.fill")
                            .font(YolloaTypography.caption)
                            .foregroundStyle(YolloaColor.success)
                    }
                }

                Text(lesson.title)
                    .font(YolloaTypography.cardTitle)
                    .foregroundStyle(YolloaColor.primaryInk)
                    .multilineTextAlignment(.leading)

                Text(lesson.subtitle)
                    .font(YolloaTypography.cardSubtitle)
                    .foregroundStyle(YolloaColor.secondaryInk)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
        }
        .padding(YolloaSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .yolloaCardStyle()
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens \(lesson.title) guide")
    }
}

/// Editorial micro-guide reader with takeaways and persistent read-completion state.
public struct LearnArticleDetailView: View {
    @AppStorage("yolloa.learn.readLessonIDs") private var readLessonIDsRaw = ""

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
        .background(YolloaColor.canvas.ignoresSafeArea())
        .navigationTitle(lesson?.category.displayTitle ?? "Guide")
    }

    private func articleContent(for lesson: LearnLesson) -> some View {
        let isRead = readLessonIDs.contains(lesson.id)

        return VStack(alignment: .leading, spacing: YolloaSpacing.lg) {
            HStack(spacing: YolloaSpacing.sm) {
                YolloaIconBadge(icon: lesson.emoji, color: lesson.badgeColor, size: 52)

                VStack(alignment: .leading, spacing: YolloaSpacing.xxs) {
                    Text(lesson.category.displayTitle.uppercased())
                        .font(YolloaTypography.sectionPill)
                        .tracking(0.8)
                        .foregroundStyle(YolloaColor.periwinkleAccent)

                    Text("\(lesson.readMinutes) min gentle read")
                        .font(YolloaTypography.caption)
                        .foregroundStyle(YolloaColor.secondaryInk)
                }

                Spacer()
            }

            Text(lesson.title)
                .font(YolloaTypography.displayTitle)
                .foregroundStyle(YolloaColor.primaryInk)

            Text(lesson.subtitle)
                .font(YolloaTypography.cardSubtitle)
                .foregroundStyle(YolloaColor.secondaryInk)

            takeawaysCard(lesson.takeaways)

            VStack(alignment: .leading, spacing: YolloaSpacing.md) {
                ForEach(Array(lesson.bodyParagraphs.enumerated()), id: \.offset) { _, paragraph in
                    Text(paragraph)
                        .font(.body)
                        .lineSpacing(5)
                        .foregroundStyle(YolloaColor.primaryInk)
                }
            }
            .padding(YolloaSpacing.md)
            .yolloaCardStyle()

            readToggleButton(for: lesson, isRead: isRead)
        }
        .padding(YolloaSpacing.md)
    }

    private func takeawaysCard(_ takeaways: [String]) -> some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.sm) {
            Text("Key takeaways")
                .font(YolloaTypography.cardTitle)
                .foregroundStyle(YolloaColor.primaryInk)

            ForEach(Array(takeaways.enumerated()), id: \.offset) { _, item in
                HStack(alignment: .top, spacing: YolloaSpacing.xs) {
                    Image(systemName: "sparkle")
                        .font(.system(.caption, weight: .bold))
                        .foregroundStyle(YolloaColor.periwinkleAccent)
                        .padding(.top, 3)
                        .accessibilityHidden(true)

                    Text(item)
                        .font(YolloaTypography.cardSubtitle)
                        .foregroundStyle(YolloaColor.primaryInk)
                }
            }
        }
        .padding(YolloaSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            YolloaColor.lavenderSurface,
            in: RoundedRectangle(cornerRadius: YolloaRadius.card, style: .continuous)
        )
    }

    @ViewBuilder
    private func readToggleButton(for lesson: LearnLesson, isRead: Bool) -> some View {
        if isRead {
            YolloaSecondaryButton(
                title: "Marked as read",
                leadingSystemImage: "checkmark.circle.fill"
            ) {
                toggleReadStatus(for: lesson.id)
            }
        } else {
            YolloaPrimaryButton(
                title: "Mark guide as read",
                trailingSystemImage: "checkmark"
            ) {
                toggleReadStatus(for: lesson.id)
            }
        }
    }

    private var missingLessonView: some View {
        VStack(spacing: YolloaSpacing.md) {
            YolloaOrbMascotView(mood: .thinking, size: 64)
            Text("Guide not found")
                .font(YolloaTypography.editorialHeadline)
                .foregroundStyle(YolloaColor.primaryInk)
            Text("This micro-guide may have been moved. Try browsing the Learn Hub.")
                .font(YolloaTypography.cardSubtitle)
                .foregroundStyle(YolloaColor.secondaryInk)
                .multilineTextAlignment(.center)
        }
        .padding(YolloaSpacing.xl)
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
