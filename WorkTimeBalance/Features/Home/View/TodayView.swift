import SwiftData
import SwiftUI

#if os(macOS)
import AppKit
#endif

struct TodayView: View {
    let editRequestID: UUID?
    let refreshRequestID: UUID?
    let onWorkDayChanged: () -> Void

    @Environment(\.modelContext) private var modelContext
    @State private var viewModel = TodayViewModel()

    init(
        editRequestID: UUID? = nil,
        refreshRequestID: UUID? = nil,
        onWorkDayChanged: @escaping () -> Void = {}
    ) {
        self.editRequestID = editRequestID
        self.refreshRequestID = refreshRequestID
        self.onWorkDayChanged = onWorkDayChanged
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    statusCard
                    if viewModel.canUseFlexibleDay {
                        flexibleDayCard
                    }
                    scheduleCard
                    summaryCard
                    secondaryActions
                }
                .padding()
                .padding(.bottom, 96)
            }
            .background(Self.groupedBackground)
            .navigationTitle(TodayLocalization.Today.title)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        viewModel.beginEditingToday()
                    } label: {
                        Image(systemName: "pencil")
                    }
                    .accessibilityLabel(TodayLocalization.Today.Actions.editToday)
                }
            }
            .safeAreaInset(edge: .bottom) {
                primaryActionBar
            }
            .sheet(isPresented: $viewModel.isEditingToday) {
                TodayEditSheet(
                    viewModel: viewModel,
                    modelContext: modelContext,
                    onSaved: notifyWorkDayChangedIfNeeded
                )
            }
            .onAppear {
                viewModel.loadToday(modelContext: modelContext)
            }
            .onChange(of: editRequestID) { _, requestID in
                guard requestID != nil else {
                    return
                }

                viewModel.loadToday(modelContext: modelContext)
                viewModel.beginEditingToday()
            }
            .onChange(of: refreshRequestID) { _, requestID in
                guard requestID != nil else {
                    return
                }

                viewModel.loadToday(modelContext: modelContext)
            }
            .task {
                while !Task.isCancelled {
                    viewModel.refreshCurrentTime()
                    try? await Task.sleep(for: .seconds(1))
                }
            }
        }
    }

    private static var groupedBackground: Color {
#if os(iOS)
        Color(.systemGroupedBackground)
#elseif os(macOS)
        Color(nsColor: .windowBackgroundColor)
#else
        Color(.background)
#endif
    }

    private var statusCard: some View {
        TodayCard {
            VStack(alignment: .leading, spacing: 12) {
                Label {
                    Text(TodayLocalization.Today.statusTitle)
                } icon: {
                    Image(systemName: "clock.badge")
                }
                .font(.headline)

                Text(TodayLocalization.Today.status(viewModel.status))
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.primary)
            }
        }
    }

    private var scheduleCard: some View {
        TodayCard {
            VStack(spacing: 14) {
                Button {
                    viewModel.beginEditingToday()
                } label: {
                    TodayValueRow(
                        title: TodayLocalization.Today.checkInTime,
                        value: viewModel.checkInText,
                        systemImage: "arrow.right.circle",
                        showsEditIndicator: true
                    )
                }
                .buttonStyle(.plain)

                Divider()

                Button {
                    viewModel.beginEditingToday()
                } label: {
                    TodayValueRow(
                        title: TodayLocalization.Today.checkOutTime,
                        value: viewModel.checkOutText,
                        systemImage: "arrow.left.circle",
                        showsEditIndicator: true
                    )
                }
                .buttonStyle(.plain)

                if let balanceAdjustedLeaveTime = viewModel.balanceAdjustedLeaveTimeText {
                    Divider()

                    TodayValueRow(
                        title: TodayLocalization.Today.balanceAdjustedLeaveTime,
                        value: balanceAdjustedLeaveTime,
                        systemImage: "plusminus.circle"
                    )
                }

                Divider()

                TodayValueRow(
                    title: TodayLocalization.Today.recommendedLeaveTime,
                    value: viewModel.recommendedLeaveTimeText,
                    isHighlighted: true
                )
            }
        }
    }

    private var flexibleDayCard: some View {
        TodayCard {
            VStack(alignment: .leading, spacing: 8) {
                Toggle(
                    isOn: Binding(
                        get: { viewModel.isFlexibleDay },
                        set: { isEnabled in
                            viewModel.setFlexibleDay(isEnabled, modelContext: modelContext)
                            notifyWorkDayChangedIfNeeded()
                        }
                    )
                ) {
                    Text(TodayLocalization.Today.flexibleDay)
                        .font(.headline)
                }

                Text(TodayLocalization.Today.flexibleDayFooter)
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                if viewModel.isFlexibleDay,
                   let endTime = viewModel.flexibleDayEndTimeText {
                    Text(endTime)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.tint)
                }
            }
        }
    }

    private var summaryCard: some View {
        TodayCard {
            VStack(alignment: .leading, spacing: 14) {
                Text(TodayLocalization.Today.summarySection)
                    .font(.headline)

                TodayValueRow(
                    title: TodayLocalization.Today.workedTime,
                    value: viewModel.workedTimeText,
                    systemImage: "timer"
                )

                Divider()

                TodayValueRow(
                    title: TodayLocalization.Today.remainingTime,
                    value: viewModel.remainingTimeText,
                    systemImage: "hourglass"
                )

                Divider()

                TodayValueRow(
                    title: TodayLocalization.Today.monthlyBalance,
                    value: viewModel.currentMonthlyBalanceText,
                    systemImage: "calendar.badge.clock"
                )
            }
        }
    }

    private var primaryActionBar: some View {
        Group {
            if let primaryAction = viewModel.primaryAction {
                WorkBalanceBottomActionBar(
                    title: title(for: primaryAction),
                    systemImage: systemImage(for: primaryAction)
                ) {
                    perform(primaryAction)
                }
            }
        }
    }

    private var secondaryActions: some View {
        VStack(spacing: 12) {
            if viewModel.canUndoCheckOut {
                Button {
                    viewModel.undoCheckOut(modelContext: modelContext)
                    notifyWorkDayChangedIfNeeded()
                } label: {
                    Label {
                        Text(TodayLocalization.Today.Actions.undoCheckOut)
                            .lineLimit(2)
                            .minimumScaleFactor(0.85)
                            .multilineTextAlignment(.center)
                    } icon: {
                        Image(systemName: "arrow.uturn.backward")
                    }
                    .frame(maxWidth: .infinity, minHeight: 52)
                }
                .buttonStyle(.bordered)
            }
        }
    }

    private func perform(_ action: TodayPrimaryAction) {
        switch action {
        case .checkIn:
            viewModel.checkInNow(modelContext: modelContext)
        case .checkOut:
            viewModel.checkOutNow(modelContext: modelContext)
        }
        notifyWorkDayChangedIfNeeded()
    }

    private func notifyWorkDayChangedIfNeeded() {
        if viewModel.lastPersistenceError == nil {
            onWorkDayChanged()
        }
    }

    private func title(for action: TodayPrimaryAction) -> LocalizedStringKey {
        switch action {
        case .checkIn:
            TodayLocalization.Today.Actions.checkIn
        case .checkOut:
            TodayLocalization.Today.Actions.checkOut
        }
    }

    private func systemImage(for action: TodayPrimaryAction) -> String {
        switch action {
        case .checkIn:
            "play.fill"
        case .checkOut:
            "stop.fill"
        }
    }
}

private struct TodayEditSheet: View {
    @Bindable var viewModel: TodayViewModel
    let modelContext: ModelContext
    let onSaved: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker(
                        selection: $viewModel.draftCheckIn,
                        displayedComponents: [.hourAndMinute]
                    ) {
                        Text(TodayLocalization.Today.checkInTime)
                    }
                }

                Section {
                    DatePicker(
                        selection: $viewModel.draftCheckOut,
                        displayedComponents: [.hourAndMinute]
                    ) {
                        Text(TodayLocalization.Today.checkOutTime)
                    }
                }

                if viewModel.canEditFlexibleDay {
                    Section {
                        Toggle(
                            TodayLocalization.Today.flexibleDay,
                            isOn: $viewModel.draftIsFlexibleDay
                        )
                    } footer: {
                        Text(TodayLocalization.Today.flexibleDayFooter)
                    }
                }

                if viewModel.canDeleteToday {
                    Section {
                        Button(role: .destructive) {
                            viewModel.deleteToday(modelContext: modelContext)
                            if viewModel.lastPersistenceError == nil {
                                onSaved()
                            }
                        } label: {
                            Text(TodayLocalization.Today.Edit.deleteDay)
                        }
                    }
                }
            }
            .navigationTitle(TodayLocalization.Today.Edit.title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        viewModel.cancelEditingToday()
                    } label: {
                        Text(TodayLocalization.Common.cancel)
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        viewModel.saveEditedToday(modelContext: modelContext)
                        if viewModel.lastPersistenceError == nil {
                            onSaved()
                        }
                    } label: {
                        Text(TodayLocalization.Common.save)
                    }
                }
            }
        }
    }
}

private struct TodayCard<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    private static var cardBackground: Color {
#if os(iOS)
        Color(.secondarySystemGroupedBackground)
#elseif os(macOS)
        Color(nsColor: .controlBackgroundColor)
#else
        Color(.background)
#endif
    }

    var body: some View {
        content
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Self.cardBackground, in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct TodayValueRow: View {
    let title: LocalizedStringKey
    let value: String?
    var systemImage: String? = nil
    var showsEditIndicator = false
    var isHighlighted = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            if let systemImage {
                Image(systemName: systemImage)
                    .foregroundStyle(isHighlighted ? Color.accentColor : Color.secondary)
                    .frame(width: 24)
            }

            Text(title)
                .fontWeight(isHighlighted ? .semibold : .regular)
                .foregroundStyle(isHighlighted ? Color.primary : Color.secondary)

            Spacer(minLength: 12)

            HStack(spacing: 6) {
                valueText
                    .fontWeight(isHighlighted ? .bold : .semibold)
                    .foregroundStyle(isHighlighted ? Color.accentColor : Color.primary)
                    .multilineTextAlignment(.trailing)

                if showsEditIndicator {
                    Image(systemName: "pencil")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .font(.body)
        .padding(isHighlighted ? 12 : 0)
        .background {
            if isHighlighted {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.accentColor.opacity(0.12))
            }
        }
    }

    @ViewBuilder
    private var valueText: some View {
        if let value {
            Text(value)
        } else {
            Text(TodayLocalization.Common.notSet)
        }
    }
}

@MainActor
private enum TodayViewPreviewData {
    static func checkedInContainer() -> ModelContainer {
        makeContainer(includeCheckOut: false)
    }

    static func checkedOutContainer() -> ModelContainer {
        makeContainer(includeCheckOut: true)
    }

    private static func makeContainer(includeCheckOut: Bool) -> ModelContainer {
        let schema = Schema([WorkDay.self])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try! ModelContainer(for: schema, configurations: [configuration])
        seed(container: container, includeCheckOut: includeCheckOut)
        return container
    }

    private static func seed(container: ModelContainer, includeCheckOut: Bool) {
        let calendar = Calendar.current
        let now = Date()
        let today = calendar.startOfDay(for: now)
        let checkIn = now.addingTimeInterval(-2 * 60 * 60)
        let checkOut = includeCheckOut ? checkIn.addingTimeInterval(9.5 * 60 * 60) : nil

        container.mainContext.insert(
            WorkDay(
                day: today,
                checkIn: checkIn,
                checkOut: checkOut,
                lunchBreakDuration: 45 * 60
            )
        )

        if let previousDay = calendar.date(byAdding: .day, value: -1, to: today),
           let previousCheckIn = calendar.date(bySettingHour: 8, minute: 30, second: 0, of: previousDay),
           let previousCheckOut = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: previousDay) {
            container.mainContext.insert(
                WorkDay(
                    day: previousDay,
                    checkIn: previousCheckIn,
                    checkOut: previousCheckOut,
                    lunchBreakDuration: 45 * 60
                )
            )
        }

        try? container.mainContext.save()
    }
}

#Preview("Checked In") {
    TodayView()
        .modelContainer(TodayViewPreviewData.checkedInContainer())
}

#Preview("Checked Out") {
    TodayView()
        .modelContainer(TodayViewPreviewData.checkedOutContainer())
}
