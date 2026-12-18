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
        .background(OrbitoaColor.canvas)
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
            VStack(spacing: OrbitoaSpacing.sm) {
                OrbitoaPrimaryButton(
                    title: activeViewModel.isBusy ? "Working..." : "Sync Today's Events",
                    trailingSystemImage: "arrow.triangle.2.circlepath",
                    isEnabled: !activeViewModel.isBusy
                ) {
                    Task {
                        await activeViewModel.syncVisibleCalendars(for: Date(), in: modelContext)
                    }
                }
                .accessibilityHint("Imports and updates today's events from visible calendars")

                HStack(spacing: OrbitoaSpacing.sm) {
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

                OrbitoaSecondaryButton(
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
        color: OrbitoaBadgeColor,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
                OrbitoaIconBadge(icon: systemImage, isSystemImage: true, color: color, size: 36)

                Text(title)
                    .font(OrbitoaTypography.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)
            }
            .padding(OrbitoaSpacing.sm)
            .frame(maxWidth: .infinity, minHeight: 88, alignment: .topLeading)
            .orbitoaCardStyle(cornerRadius: OrbitoaRadius.md)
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
                VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
                    if let error = activeViewModel.errorMessage, !error.isEmpty {
                        bannerView(text: error, isError: true)
                            .orbitoaAutoDismiss(id: "err-\(error)", after: .seconds(4.5)) {
                                activeViewModel.errorMessage = nil
                            }
                    } else if let status = activeViewModel.statusMessage, !status.isEmpty {
                        bannerView(text: status, isError: false)
                            .orbitoaAutoDismiss(id: "status-\(status)", after: .seconds(3.5)) {
                                activeViewModel.statusMessage = nil
                            }
                    }

                    if let summary = activeViewModel.lastSyncSummary {
                        Text(
                            "Last sync: \(summary.importedCount) imported, "
                                + "\(summary.updatedCount) updated, \(summary.skippedCount) skipped"
                        )
                        .font(OrbitoaTypography.caption)
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                    }
                }
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 8, trailing: 16))
            }
        }
    }

    func bannerView(text: String, isError: Bool) -> some View {
        let accent = isError ? OrbitoaColor.destructive : OrbitoaColor.success
        return HStack(spacing: OrbitoaSpacing.xs) {
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .foregroundStyle(accent)
                .accessibilityHidden(true)

            Text(text)
                .font(OrbitoaTypography.caption)
                .foregroundStyle(OrbitoaColor.primaryInk)
        }
        .padding(OrbitoaSpacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            accent.opacity(0.12),
            in: RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous)
        )
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    var connectedCalendarsSections: some View {
        if connections.isEmpty {
            Section {
                VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
                    Text("No calendars connected yet")
                        .font(OrbitoaTypography.cardTitle)
                        .foregroundStyle(OrbitoaColor.primaryInk)

                    Text("Connect Apple Calendar, link Google Calendar, or add a custom feed above.")
                        .font(OrbitoaTypography.cardSubtitle)
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                }
                .padding(OrbitoaSpacing.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .orbitoaCardStyle()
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
                    .font(OrbitoaTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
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
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            HStack(spacing: OrbitoaSpacing.md) {
                OrbitoaOrbMascotView(mood: isBusy ? .thinking : .happy, size: 48)

                VStack(alignment: .leading, spacing: OrbitoaSpacing.xxs) {
                    Text("Calendar Sync")
                        .font(OrbitoaTypography.editorialHeadline)
                        .foregroundStyle(OrbitoaColor.primaryInk)

                    Text("Overlay Apple and Google events onto your Today timeline.")
                        .font(OrbitoaTypography.cardSubtitle)
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                }
            }

            HStack(spacing: OrbitoaSpacing.xs) {
                Image(systemName: appleStatus.isAuthorized ? "checkmark.seal.fill" : "calendar")
                    .font(.system(.caption, weight: .semibold))
                    .foregroundStyle(
                        appleStatus.isAuthorized ? OrbitoaColor.success : OrbitoaColor.periwinkleAccent
                    )
                    .accessibilityHidden(true)

                Text("Apple Calendar: \(appleStatus.displayName)")
                    .font(OrbitoaTypography.caption)
                    .foregroundStyle(OrbitoaColor.primaryInk)
            }
            .padding(.horizontal, OrbitoaSpacing.sm)
            .padding(.vertical, OrbitoaSpacing.xs)
            .background(OrbitoaColor.elevatedSurface, in: Capsule())
            .accessibilityElement(children: .combine)
        }
        .padding(OrbitoaSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            reduceTransparency ? OrbitoaColor.elevatedSurface : OrbitoaColor.lavenderSurface,
            in: RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
                .strokeBorder(OrbitoaColor.divider, lineWidth: reduceTransparency ? 1 : 0)
        )
    }
}
