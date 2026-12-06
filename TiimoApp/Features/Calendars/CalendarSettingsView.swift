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
        .background(TiimoColor.canvas)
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
            VStack(spacing: TiimoSpacing.sm) {
                TiimoPrimaryButton(
                    title: activeViewModel.isBusy ? "Working..." : "Sync Today's Events",
                    trailingSystemImage: "arrow.triangle.2.circlepath",
                    isEnabled: !activeViewModel.isBusy
                ) {
                    Task {
                        await activeViewModel.syncVisibleCalendars(for: Date(), in: modelContext)
                    }
                }
                .accessibilityHint("Imports and updates today's events from visible calendars")

                HStack(spacing: TiimoSpacing.sm) {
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

                TiimoSecondaryButton(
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
        color: TiimoBadgeColor,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: TiimoSpacing.xs) {
                TiimoIconBadge(icon: systemImage, isSystemImage: true, color: color, size: 36)

                Text(title)
                    .font(TiimoTypography.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(TiimoColor.primaryInk)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)
            }
            .padding(TiimoSpacing.sm)
            .frame(maxWidth: .infinity, minHeight: 88, alignment: .topLeading)
            .tiimoCardStyle(cornerRadius: TiimoRadius.md)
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
                VStack(alignment: .leading, spacing: TiimoSpacing.xs) {
                    if let error = activeViewModel.errorMessage, !error.isEmpty {
                        bannerView(text: error, isError: true)
                    } else if let status = activeViewModel.statusMessage, !status.isEmpty {
                        bannerView(text: status, isError: false)
                    }

                    if let summary = activeViewModel.lastSyncSummary {
                        Text(
                            "Last sync: \(summary.importedCount) imported, "
                                + "\(summary.updatedCount) updated, \(summary.skippedCount) skipped"
                        )
                        .font(TiimoTypography.caption)
                        .foregroundStyle(TiimoColor.secondaryInk)
                    }
                }
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 8, trailing: 16))
            }
        }
    }

    func bannerView(text: String, isError: Bool) -> some View {
        let accent = isError ? TiimoColor.destructive : TiimoColor.success
        return HStack(spacing: TiimoSpacing.xs) {
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .foregroundStyle(accent)
                .accessibilityHidden(true)

            Text(text)
                .font(TiimoTypography.caption)
                .foregroundStyle(TiimoColor.primaryInk)
        }
        .padding(TiimoSpacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            accent.opacity(0.12),
            in: RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous)
        )
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    var connectedCalendarsSections: some View {
        if connections.isEmpty {
            Section {
                VStack(alignment: .leading, spacing: TiimoSpacing.xs) {
                    Text("No calendars connected yet")
                        .font(TiimoTypography.cardTitle)
                        .foregroundStyle(TiimoColor.primaryInk)

                    Text("Connect Apple Calendar, link Google Calendar, or add a custom feed above.")
                        .font(TiimoTypography.cardSubtitle)
                        .foregroundStyle(TiimoColor.secondaryInk)
                }
                .padding(TiimoSpacing.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .tiimoCardStyle()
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
                    .font(TiimoTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(TiimoColor.secondaryInk)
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
        VStack(alignment: .leading, spacing: TiimoSpacing.sm) {
            HStack(spacing: TiimoSpacing.md) {
                TiimoOrbMascotView(mood: isBusy ? .thinking : .happy, size: 48)

                VStack(alignment: .leading, spacing: TiimoSpacing.xxs) {
                    Text("Calendar Sync")
                        .font(TiimoTypography.editorialHeadline)
                        .foregroundStyle(TiimoColor.primaryInk)

                    Text("Overlay Apple and Google events onto your Today timeline.")
                        .font(TiimoTypography.cardSubtitle)
                        .foregroundStyle(TiimoColor.secondaryInk)
                }
            }

            HStack(spacing: TiimoSpacing.xs) {
                Image(systemName: appleStatus.isAuthorized ? "checkmark.seal.fill" : "calendar")
                    .font(.system(.caption, weight: .semibold))
                    .foregroundStyle(
                        appleStatus.isAuthorized ? TiimoColor.success : TiimoColor.periwinkleAccent
                    )
                    .accessibilityHidden(true)

                Text("Apple Calendar: \(appleStatus.displayName)")
                    .font(TiimoTypography.caption)
                    .foregroundStyle(TiimoColor.primaryInk)
            }
            .padding(.horizontal, TiimoSpacing.sm)
            .padding(.vertical, TiimoSpacing.xs)
            .background(TiimoColor.elevatedSurface, in: Capsule())
            .accessibilityElement(children: .combine)
        }
        .padding(TiimoSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            reduceTransparency ? TiimoColor.elevatedSurface : TiimoColor.lavenderSurface,
            in: RoundedRectangle(cornerRadius: TiimoRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: TiimoRadius.card, style: .continuous)
                .strokeBorder(TiimoColor.divider, lineWidth: reduceTransparency ? 1 : 0)
        )
    }
}
