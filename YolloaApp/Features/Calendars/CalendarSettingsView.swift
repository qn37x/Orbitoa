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
        .background(YolloaColor.canvas)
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
            VStack(spacing: YolloaSpacing.sm) {
                YolloaPrimaryButton(
                    title: activeViewModel.isBusy ? "Working..." : "Sync Today's Events",
                    trailingSystemImage: "arrow.triangle.2.circlepath",
                    isEnabled: !activeViewModel.isBusy
                ) {
                    Task {
                        await activeViewModel.syncVisibleCalendars(for: Date(), in: modelContext)
                    }
                }
                .accessibilityHint("Imports and updates today's events from visible calendars")

                HStack(spacing: YolloaSpacing.sm) {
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

                YolloaSecondaryButton(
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
        color: YolloaBadgeColor,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
                YolloaIconBadge(icon: systemImage, isSystemImage: true, color: color, size: 36)

                Text(title)
                    .font(YolloaTypography.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(YolloaColor.primaryInk)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)
            }
            .padding(YolloaSpacing.sm)
            .frame(maxWidth: .infinity, minHeight: 88, alignment: .topLeading)
            .yolloaCardStyle(cornerRadius: YolloaRadius.md)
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
                VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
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
                        .font(YolloaTypography.caption)
                        .foregroundStyle(YolloaColor.secondaryInk)
                    }
                }
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 8, trailing: 16))
            }
        }
    }

    func bannerView(text: String, isError: Bool) -> some View {
        let accent = isError ? YolloaColor.destructive : YolloaColor.success
        return HStack(spacing: YolloaSpacing.xs) {
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .foregroundStyle(accent)
                .accessibilityHidden(true)

            Text(text)
                .font(YolloaTypography.caption)
                .foregroundStyle(YolloaColor.primaryInk)
        }
        .padding(YolloaSpacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            accent.opacity(0.12),
            in: RoundedRectangle(cornerRadius: YolloaRadius.sm, style: .continuous)
        )
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    var connectedCalendarsSections: some View {
        if connections.isEmpty {
            Section {
                VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
                    Text("No calendars connected yet")
                        .font(YolloaTypography.cardTitle)
                        .foregroundStyle(YolloaColor.primaryInk)

                    Text("Connect Apple Calendar, link Google Calendar, or add a custom feed above.")
                        .font(YolloaTypography.cardSubtitle)
                        .foregroundStyle(YolloaColor.secondaryInk)
                }
                .padding(YolloaSpacing.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .yolloaCardStyle()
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
                    .font(YolloaTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(YolloaColor.secondaryInk)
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
        VStack(alignment: .leading, spacing: YolloaSpacing.sm) {
            HStack(spacing: YolloaSpacing.md) {
                YolloaOrbMascotView(mood: isBusy ? .thinking : .happy, size: 48)

                VStack(alignment: .leading, spacing: YolloaSpacing.xxs) {
                    Text("Calendar Sync")
                        .font(YolloaTypography.editorialHeadline)
                        .foregroundStyle(YolloaColor.primaryInk)

                    Text("Overlay Apple and Google events onto your Today timeline.")
                        .font(YolloaTypography.cardSubtitle)
                        .foregroundStyle(YolloaColor.secondaryInk)
                }
            }

            HStack(spacing: YolloaSpacing.xs) {
                Image(systemName: appleStatus.isAuthorized ? "checkmark.seal.fill" : "calendar")
                    .font(.system(.caption, weight: .semibold))
                    .foregroundStyle(
                        appleStatus.isAuthorized ? YolloaColor.success : YolloaColor.periwinkleAccent
                    )
                    .accessibilityHidden(true)

                Text("Apple Calendar: \(appleStatus.displayName)")
                    .font(YolloaTypography.caption)
                    .foregroundStyle(YolloaColor.primaryInk)
            }
            .padding(.horizontal, YolloaSpacing.sm)
            .padding(.vertical, YolloaSpacing.xs)
            .background(YolloaColor.elevatedSurface, in: Capsule())
            .accessibilityElement(children: .combine)
        }
        .padding(YolloaSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            reduceTransparency ? YolloaColor.elevatedSurface : YolloaColor.lavenderSurface,
            in: RoundedRectangle(cornerRadius: YolloaRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: YolloaRadius.card, style: .continuous)
                .strokeBorder(YolloaColor.divider, lineWidth: reduceTransparency ? 1 : 0)
        )
    }
}
