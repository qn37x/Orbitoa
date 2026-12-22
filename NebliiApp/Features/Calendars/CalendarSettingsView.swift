import SwiftData
import SwiftUI

/// Calendar integration management screen for Apple EventKit, Google Calendar, and manual feeds.
public struct CalendarSettingsView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \CalendarConnection.calendarTitle) private var connections: [CalendarConnection]

    @State private var fallbackViewModel: CalendarsViewModel?
    private let injectedViewModel: CalendarsViewModel?

    public init(viewModel: CalendarsViewModel? = nil) {
        self.injectedViewModel = viewModel
        _fallbackViewModel = State(initialValue: viewModel == nil ? CalendarsViewModel() : nil)
    }

    private var activeViewModel: CalendarsViewModel {
        if let injectedViewModel {
            return injectedViewModel
        }
        if let fallbackViewModel {
            return fallbackViewModel
        }
        return CalendarsViewModel()
    }

    private var appleConnections: [CalendarConnection] {
        connections.filter { $0.provider == .appleEventKit }
    }

    private var googleConnections: [CalendarConnection] {
        connections.filter { $0.provider == .googleCalendar }
    }

    public var body: some View {
        List {
            headerSection
            actionsSection
            feedbackSection
            connectedCalendarsSections
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(NebliiColor.canvas)
        .navigationTitle("Calendar Sync")
        .onAppear {
            activeViewModel.refreshAppleAuthorizationStatus()
        }
        .sheet(isPresented: googleSheetBinding) {
            GoogleCalendarConnectSheet(
                emailInput: googleEmailBinding,
                isConnecting: activeViewModel.isBusy,
                errorMessage: activeViewModel.errorMessage
            ) { email in
                Task {
                    await activeViewModel.connectGoogleCalendar(email: email, in: modelContext)
                }
            }
        }
        .sheet(isPresented: addSheetBinding) {
            AddCalendarSheet(errorMessage: activeViewModel.errorMessage) { draft in
                activeViewModel.addCustomCalendar(draft: draft, in: modelContext)
            }
        }
    }
}

private extension CalendarSettingsView {
    var googleSheetBinding: Binding<Bool> {
        Binding(
            get: { activeViewModel.isShowingGoogleSheet },
            set: { activeViewModel.isShowingGoogleSheet = $0 }
        )
    }

    var addSheetBinding: Binding<Bool> {
        Binding(
            get: { activeViewModel.isShowingAddCalendarSheet },
            set: { activeViewModel.isShowingAddCalendarSheet = $0 }
        )
    }

    var googleEmailBinding: Binding<String> {
        Binding(
            get: { activeViewModel.googleEmailInput },
            set: { activeViewModel.googleEmailInput = $0 }
        )
    }

    var headerSection: some View {
        Section {
            CalendarSettingsHeaderCard(
                appleStatus: activeViewModel.appleStatus,
                isBusy: activeViewModel.isBusy,
                reduceTransparency: reduceTransparency
            )
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
        }
    }

    var actionsSection: some View {
        Section {
            VStack(spacing: NebliiSpacing.sm) {
                NebliiPrimaryButton(
                    title: activeViewModel.isBusy ? "Working..." : "Sync Today's Events",
                    trailingSystemImage: "arrow.triangle.2.circlepath",
                    isEnabled: !activeViewModel.isBusy
                ) {
                    Task {
                        await activeViewModel.syncVisibleCalendars(for: Date(), in: modelContext)
                    }
                }
                .accessibilityHint("Imports and updates today's events from visible calendars")

                HStack(spacing: NebliiSpacing.sm) {
                    actionTileButton(
                        title: "Connect Apple Calendar",
                        systemImage: "calendar.badge.plus",
                        color: .lavender
                    ) {
                        Task {
                            await activeViewModel.connectAppleCalendar(in: modelContext)
                        }
                    }

                    actionTileButton(
                        title: "Connect Google Calendar",
                        systemImage: "globe",
                        color: .mint
                    ) {
                        activeViewModel.errorMessage = nil
                        activeViewModel.isShowingGoogleSheet = true
                    }
                }

                NebliiSecondaryButton(
                    title: "Add Calendar",
                    leadingSystemImage: "plus"
                ) {
                    activeViewModel.errorMessage = nil
                    activeViewModel.isShowingAddCalendarSheet = true
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 8, trailing: 16))
        }
    }

    func actionTileButton(
        title: String,
        systemImage: String,
        color: NebliiBadgeColor,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
                NebliiIconBadge(icon: systemImage, isSystemImage: true, color: color, size: 36)

                Text(title)
                    .font(NebliiTypography.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(NebliiColor.primaryInk)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)
            }
            .padding(NebliiSpacing.sm)
            .frame(maxWidth: .infinity, minHeight: 88, alignment: .topLeading)
            .nebliiCardStyle(cornerRadius: NebliiRadius.md)
        }
        .buttonStyle(.plain)
        .disabled(activeViewModel.isBusy)
        .accessibilityLabel(title)
    }

    @ViewBuilder
    var feedbackSection: some View {
        if activeViewModel.errorMessage != nil
            || activeViewModel.statusMessage != nil
            || activeViewModel.lastSyncSummary != nil {
            Section {
                VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
                    if let error = activeViewModel.errorMessage, !error.isEmpty {
                        bannerView(text: error, isError: true)
                            .nebliiAutoDismiss(id: "err-\(error)", after: .seconds(4.5)) {
                                activeViewModel.errorMessage = nil
                            }
                    } else if let status = activeViewModel.statusMessage, !status.isEmpty {
                        bannerView(text: status, isError: false)
                            .nebliiAutoDismiss(id: "status-\(status)", after: .seconds(3.5)) {
                                activeViewModel.statusMessage = nil
                            }
                    }

                    if let summary = activeViewModel.lastSyncSummary {
                        Text(
                            "Last sync: \(summary.importedCount) imported, "
                                + "\(summary.updatedCount) updated, \(summary.skippedCount) skipped"
                        )
                        .font(NebliiTypography.caption)
                        .foregroundStyle(NebliiColor.secondaryInk)
                    }
                }
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 8, trailing: 16))
            }
        }
    }

    func bannerView(text: String, isError: Bool) -> some View {
        let accent = isError ? NebliiColor.destructive : NebliiColor.success
        return HStack(spacing: NebliiSpacing.xs) {
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .foregroundStyle(accent)
                .accessibilityHidden(true)

            Text(text)
                .font(NebliiTypography.caption)
                .foregroundStyle(NebliiColor.primaryInk)
        }
        .padding(NebliiSpacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            accent.opacity(0.12),
            in: RoundedRectangle(cornerRadius: NebliiRadius.sm, style: .continuous)
        )
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    var connectedCalendarsSections: some View {
        if connections.isEmpty {
            Section {
                VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
                    Text("No calendars connected yet")
                        .font(NebliiTypography.cardTitle)
                        .foregroundStyle(NebliiColor.primaryInk)

                    Text("Connect Apple Calendar, link Google Calendar, or add a custom feed above.")
                        .font(NebliiTypography.cardSubtitle)
                        .foregroundStyle(NebliiColor.secondaryInk)
                }
                .padding(NebliiSpacing.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .nebliiCardStyle()
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 16, trailing: 16))
            }
        } else {
            providerSection(title: "Apple Calendar", items: appleConnections)
            providerSection(title: "Google Calendar", items: googleConnections)
        }
    }

    @ViewBuilder
    func providerSection(title: String, items: [CalendarConnection]) -> some View {
        if !items.isEmpty {
            Section {
                ForEach(items) { connection in
                    CalendarConnectionRow(
                        connection: connection,
                        onToggleEnabled: {
                            performRowAction {
                                activeViewModel.toggleEnabled(connection, in: modelContext)
                            }
                        },
                        onToggleVisibility: {
                            performRowAction {
                                activeViewModel.toggleTimelineVisibility(connection, in: modelContext)
                            }
                        }
                    )
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
                    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                        Button(role: .destructive) {
                            performRowAction {
                                activeViewModel.removeConnection(connection, in: modelContext)
                            }
                        } label: {
                            Label("Disconnect", systemImage: "trash")
                        }
                    }
                }
            } header: {
                Text(title.uppercased())
                    .font(NebliiTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(NebliiColor.secondaryInk)
            }
        }
    }

    func performRowAction(_ action: () -> Void) {
        if reduceMotion {
            action()
        } else {
            withAnimation(.snappy(duration: 0.22)) {
                action()
            }
        }
    }
}

private struct CalendarSettingsHeaderCard: View {
    let appleStatus: CalendarAuthorizationStatus
    let isBusy: Bool
    let reduceTransparency: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            HStack(spacing: NebliiSpacing.md) {
                NebliiOrbMascotView(mood: isBusy ? .thinking : .happy, size: 48)

                VStack(alignment: .leading, spacing: NebliiSpacing.xxs) {
                    Text("Calendar Sync")
                        .font(NebliiTypography.editorialHeadline)
                        .foregroundStyle(NebliiColor.primaryInk)

                    Text("Overlay Apple and Google events onto your Today timeline.")
                        .font(NebliiTypography.cardSubtitle)
                        .foregroundStyle(NebliiColor.secondaryInk)
                }
            }

            HStack(spacing: NebliiSpacing.xs) {
                Image(systemName: appleStatus.isAuthorized ? "checkmark.seal.fill" : "calendar")
                    .font(.system(.caption, weight: .semibold))
                    .foregroundStyle(
                        appleStatus.isAuthorized ? NebliiColor.success : NebliiColor.periwinkleAccent
                    )
                    .accessibilityHidden(true)

                Text("Apple Calendar: \(appleStatus.displayName)")
                    .font(NebliiTypography.caption)
                    .foregroundStyle(NebliiColor.primaryInk)
            }
            .padding(.horizontal, NebliiSpacing.sm)
            .padding(.vertical, NebliiSpacing.xs)
            .background(NebliiColor.elevatedSurface, in: Capsule())
            .accessibilityElement(children: .combine)
        }
        .padding(NebliiSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            reduceTransparency ? NebliiColor.elevatedSurface : NebliiColor.lavenderSurface,
            in: RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
                .strokeBorder(NebliiColor.divider, lineWidth: reduceTransparency ? 1 : 0)
        )
    }
}
