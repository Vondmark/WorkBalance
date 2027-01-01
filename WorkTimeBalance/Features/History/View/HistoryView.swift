import SwiftData
import SwiftUI

#if os(macOS)
import AppKit
#endif

private enum HistoryDisplayMode: String, CaseIterable, Identifiable {
    case calendar
    case list

    var id: String {
        rawValue
    }

    var title: LocalizedStringKey {
        switch self {
        case .list:
            TodayLocalization.History.DisplayMode.list
        case .calendar:
            TodayLocalization.History.DisplayMode.calendar
        }
    }
}

struct HistoryView: View {
    let refreshRequestID: UUID?
    let onWorkDaysChanged: () -> Void

    @Environment(\.modelContext) private var modelContext
    @State private var viewModel = HistoryViewModel()
    @State private var displayMode = HistoryDisplayMode.calendar
    @State private var pendingDeleteDays: [Date] = []
    @State private var skipsFutureDeleteConfirmations = false
    @State private var isShowingBulkMissingWorkDays = false

    private let settingsStore = AppSettingsStore()

    init(refreshRequestID: UUID? = nil, onWorkDaysChanged: @escaping () -> Void = {}) {
        self.refreshRequestID = refreshRequestID
        self.onWorkDaysChanged = onWorkDaysChanged
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    monthSummaryGrid
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                } header: {
                    Text(viewModel.monthTitle)
                }

                Section {
                    Picker("", selection: $displayMode) {
                        ForEach(HistoryDisplayMode.allCases) { mode in
                            Text(mode.title)
                                .tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
                .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))

                switch displayMode {
                case .list:
                    workdaysListSection
                case .calendar:
                    calendarSection
                }
            }
            .workBalanceHistoryListStyle()
            .navigationTitle(TodayLocalization.History.title)
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    Button {
                        isShowingBulkMissingWorkDays = true
                    } label: {
                        Image(systemName: "calendar.badge.plus")
                    }
                    .accessibilityLabel(TodayLocalization.BulkMissing.title)

                    Button {
                        viewModel.beginAddingWorkDay()
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel(TodayLocalization.History.addWorkday)
                }
            }
            .onAppear {
                viewModel.loadCurrentMonth(modelContext: modelContext)
            }
            .onChange(of: refreshRequestID) { _, requestID in
                guard requestID != nil else {
                    return
                }

                viewModel.loadCurrentMonth(modelContext: modelContext)
            }
            .sheet(isPresented: $viewModel.isEditingWorkDay) {
                HistoryWorkDayEditorView(
                    viewModel: viewModel,
                    modelContext: modelContext,
                    onSaved: onWorkDaysChanged
                )
            }
            .navigationDestination(isPresented: $isShowingBulkMissingWorkDays) {
                BulkMissingWorkDaysView(
                    modelContext: modelContext,
                    onSaved: onWorkDaysChanged
                )
            }
            .sheet(isPresented: deleteConfirmationBinding) {
                HistoryDeleteConfirmationView(
                    skipsFutureConfirmations: $skipsFutureDeleteConfirmations,
                    onCancel: cancelPendingDelete,
                    onDelete: confirmPendingDelete
                )
            }
        }
    }

    private var workdaysListSection: some View {
        Section {
            if viewModel.rows.isEmpty {
                Text(TodayLocalization.History.emptyState)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(viewModel.rows) { row in
                    Button {
                        viewModel.beginEditing(row: row, modelContext: modelContext)
                    } label: {
                        HistoryWorkDayRowView(row: row)
                    }
                    .buttonStyle(.plain)
                    .workDayMenu(for: row, onDelete: requestDelete)
                }
                .onDelete { offsets in
                    requestDelete(offsets.map { viewModel.rows[$0].day })
                }
            }
        } header: {
            Text(TodayLocalization.History.workdaysSection)
        }
    }

    private var calendarSection: some View {
        Section {
            HistoryCalendarMonthHeader(
                title: viewModel.monthTitle,
                onPrevious: {
                    viewModel.showPreviousMonth(modelContext: modelContext)
                },
                onNext: {
                    viewModel.showNextMonth(modelContext: modelContext)
                }
            )
            .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 6, trailing: 16))

            HistoryCalendarView(
                weekdaySymbols: viewModel.weekdaySymbols,
                leadingBlankDays: viewModel.calendarLeadingBlankDays,
                days: viewModel.calendarDays,
                selectedDay: viewModel.selectedCalendarDay?.day,
                onDelete: requestDelete
            ) { day in
                viewModel.selectCalendarDay(day)
            }
            .listRowInsets(EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12))

            if let selectedCalendarDay = viewModel.selectedCalendarDay {
                HistoryCalendarSelectedDayView(day: selectedCalendarDay) {
                    viewModel.beginEditingSelectedCalendarDay(modelContext: modelContext)
                }
                .contentShape(Rectangle())
                .workDayMenu(for: selectedCalendarDay.row, onDelete: requestDelete)
                .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 12, trailing: 16))
            }
        } header: {
            Text(TodayLocalization.History.DisplayMode.calendar)
        }
    }

    private var deleteConfirmationBinding: Binding<Bool> {
        Binding(
            get: { !pendingDeleteDays.isEmpty },
            set: { isPresented in
                if !isPresented {
                    cancelPendingDelete()
                }
            }
        )
    }

    private func requestDelete(_ days: [Date]) {
        guard settingsStore.confirmsWorkDayDeletion else {
            deleteWorkDays(days)
            return
        }

        skipsFutureDeleteConfirmations = false
        pendingDeleteDays = days
    }

    private func cancelPendingDelete() {
        pendingDeleteDays = []
        skipsFutureDeleteConfirmations = false
    }

    private func confirmPendingDelete() {
        guard !pendingDeleteDays.isEmpty else {
            return
        }

        if skipsFutureDeleteConfirmations {
            settingsStore.setConfirmsWorkDayDeletion(false)
        }

        deleteWorkDays(pendingDeleteDays)
        cancelPendingDelete()
    }

    private func deleteWorkDays(_ days: [Date]) {
        if viewModel.deleteWorkDays(days, modelContext: modelContext) {
            onWorkDaysChanged()
        }
    }

    private var monthSummaryGrid: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: 12)], spacing: 12) {
            HistorySummaryCard(
                title: TodayLocalization.History.totalWorkedTime,
                value: viewModel.totalWorkedTimeText,
                systemImage: "timer"
            )

            HistorySummaryCard(
                title: TodayLocalization.History.averageTimeAtWork,
                value: viewModel.averageTimeAtWorkText,
                systemImage: "chart.bar"
            )

            HistorySummaryCard(
                title: TodayLocalization.History.monthlyBalance,
                value: viewModel.monthlyBalanceText,
                systemImage: "calendar.badge.clock",
                valueStyle: balanceStyle(for: viewModel.monthlyBalance)
            )
        }
        .padding(.vertical, 8)
    }

    private func balanceStyle(for balance: TimeInterval) -> Color {
        if balance > 0 {
            return .green
        } else if balance < 0 {
            return .red
        } else {
            return .secondary
        }
    }
}

private extension View {
    func workDayMenu(for row: HistoryWorkDayRow?, onDelete: @escaping ([Date]) -> Void) -> some View {
        contextMenu {
            if let row {
                Button(role: .destructive) {
                    onDelete([row.day])
                } label: {
                    Label(TodayLocalization.Today.Edit.deleteDay, systemImage: "trash")
                }
            }
        }
    }
}

private struct HistoryCalendarView: View {
    let weekdaySymbols: [String]
    let leadingBlankDays: Int
    let days: [HistoryCalendarDay]
    let selectedDay: Date?
    let onDelete: ([Date]) -> Void
    let onSelectDay: (Date) -> Void

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 7)

    var body: some View {
        VStack(spacing: 12) {
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(weekdaySymbols, id: \.self) { symbol in
                    Text(symbol)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity)
                }
            }

            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(0..<leadingBlankDays, id: \.self) { _ in
                    Color.clear
                        .frame(width: 40, height: 40)
                        .frame(maxWidth: .infinity)
                }

                ForEach(days) { day in
                    Button {
                        onSelectDay(day.day)
                    } label: {
                        HistoryCalendarDayCell(day: day, isSelected: selectedDay == day.day)
                    }
                    .buttonStyle(.plain)
                    .workDayMenu(for: day.row, onDelete: onDelete)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

private struct HistoryCalendarDayCell: View {
    let day: HistoryCalendarDay
    let isSelected: Bool

    var body: some View {
        VStack(spacing: 4) {
            Text(day.dayNumberText)
                .font(.subheadline.weight(day.isToday || isSelected ? .bold : .semibold))
                .foregroundStyle(day.isToday || isSelected ? Color.accentColor : Color.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Circle()
                .fill(statusColor)
                .frame(width: 5, height: 5)
                .opacity(day.status == .empty ? 0.45 : 1)
        }
        .frame(width: 40, height: 40)
        .background(cellBackground, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(borderColor, lineWidth: isSelected ? 2 : (day.isToday ? 1.5 : 1))
        }
        .frame(maxWidth: .infinity)
        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private var statusColor: Color {
        switch day.status {
        case .empty:
            .secondary
        case .partial:
            .orange
        case .complete(let balance):
            balanceColor(for: balance)
        }
    }

    private var cellBackground: Color {
        if isSelected {
            return Color.accentColor.opacity(0.16)
        }

        if day.row?.isFlexibleDay == true {
            return Color.yellow.opacity(0.18)
        }

        switch day.status {
        case .empty:
            return day.isToday ? Color.accentColor.opacity(0.08) : Color.clear
        case .partial:
            return Color.orange.opacity(0.10)
        case .complete(let balance):
            return balanceColor(for: balance).opacity(0.10)
        }
    }

    private var borderColor: Color {
        if isSelected {
            return .accentColor
        }

        if day.isToday {
            return .accentColor
        }

        if day.row?.isFlexibleDay == true {
            return Color.yellow.opacity(0.65)
        }

        switch day.status {
        case .empty:
            return .clear
        case .partial:
            return Color.orange.opacity(0.35)
        case .complete(let balance):
            return balanceColor(for: balance).opacity(0.35)
        }
    }

    private func balanceColor(for balance: TimeInterval?) -> Color {
        guard let balance else {
            return .accentColor
        }

        if balance > 0 {
            return .green
        } else if balance < 0 {
            return .red
        } else {
            return .accentColor
        }
    }
}

private struct HistoryCalendarMonthHeader: View {
    let title: String
    let onPrevious: () -> Void
    let onNext: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onPrevious) {
                Image(systemName: "chevron.left")
                    .font(.headline)
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(TodayLocalization.History.Calendar.previousMonth)

            Text(title)
                .font(.headline)
                .frame(maxWidth: .infinity)
                .lineLimit(1)

            Button(action: onNext) {
                Image(systemName: "chevron.right")
                    .font(.headline)
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(TodayLocalization.History.Calendar.nextMonth)
        }
    }
}

private struct HistoryCalendarSelectedDayView: View {
    let day: HistoryCalendarDay
    let onEdit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(day.dateText)
                        .font(.headline)

                    Text(statusText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button(action: onEdit) {
                    Label(actionTitle, systemImage: day.row == nil ? "plus.circle.fill" : "pencil")
                        .labelStyle(.iconOnly)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(actionTitle)
            }

            if let row = day.row {
                if row.isFlexibleDay {
                    Label(
                        TodayLocalization.Today.flexibleDay,
                        systemImage: "calendar.badge.clock"
                    )
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                }

                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
                    GridRow {
                        HistoryMetricView(
                            title: TodayLocalization.History.checkIn,
                            value: row.checkInText
                        )

                        HistoryMetricView(
                            title: TodayLocalization.History.checkOut,
                            value: row.checkOutText
                        )
                    }

                    GridRow {
                        HistoryMetricView(
                            title: TodayLocalization.History.workedTime,
                            value: row.workedTimeText
                        )

                        HistoryMetricView(
                            title: TodayLocalization.History.dailyBalance,
                            value: row.dailyBalanceText,
                            valueStyle: balanceStyle(for: row.dailyBalance)
                        )
                    }
                }
            } else {
                Text(TodayLocalization.History.Calendar.emptyDay)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    private var actionTitle: LocalizedStringKey {
        day.row == nil ? TodayLocalization.History.Calendar.addDay : TodayLocalization.History.Calendar.editDay
    }

    private var statusText: LocalizedStringKey {
        switch day.status {
        case .empty:
            TodayLocalization.History.Calendar.emptyStatus
        case .partial:
            TodayLocalization.History.Calendar.partialStatus
        case .complete:
            TodayLocalization.History.Calendar.completeStatus
        }
    }

    private func balanceStyle(for balance: TimeInterval?) -> Color {
        guard let balance else {
            return .secondary
        }

        if balance > 0 {
            return .green
        } else if balance < 0 {
            return .red
        } else {
            return .secondary
        }
    }
}

struct DeleteWorkDayButton: View {
    let onDelete: () -> Void
    @State private var showsConfirmation = false
    @State private var skipNextTime = false
    private let settings = AppSettingsStore()

    var body: some View {
        Button(role: .destructive) {
            if settings.confirmsWorkDayDeletion {
                skipNextTime = false
                showsConfirmation = true
            } else {
                onDelete()
            }
        } label: {
            Text(TodayLocalization.Today.Edit.deleteDay)
        }
        .sheet(isPresented: $showsConfirmation) {
            HistoryDeleteConfirmationView(
                skipsFutureConfirmations: $skipNextTime,
                onCancel: { showsConfirmation = false },
                onDelete: {
                    if skipNextTime {
                        settings.setConfirmsWorkDayDeletion(false)
                    }
                    onDelete()
                }
            )
        }
    }
}

private struct HistoryDeleteConfirmationView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var skipsFutureConfirmations: Bool
    let onCancel: () -> Void
    let onDelete: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(TodayLocalization.History.deleteConfirmationMessage)
                        .foregroundStyle(.secondary)

                    Toggle(isOn: $skipsFutureConfirmations) {
                        Text(TodayLocalization.History.skipDeleteConfirmation)
                    }
                }
            }
            .navigationTitle(TodayLocalization.History.deleteConfirmationTitle)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        onCancel()
                        dismiss()
                    } label: {
                        Text(TodayLocalization.Common.cancel)
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .destructive) {
                        onDelete()
                        dismiss()
                    } label: {
                        Text(TodayLocalization.History.deleteConfirmationAction)
                    }
                }
            }
        }
        .workBalanceDeleteConfirmationFrame()
    }
}

private extension View {
    @ViewBuilder
    func workBalanceHistoryListStyle() -> some View {
#if os(iOS)
        self.listStyle(.insetGrouped)
#else
        self.listStyle(.automatic)
#endif
    }
}

private struct HistoryWorkDayEditorView: View {
    @Bindable var viewModel: HistoryViewModel
    let modelContext: ModelContext
    let onSaved: () -> Void

    var body: some View {
        NavigationStack {
            editorContent
            .navigationTitle(viewModel.editorTitle)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        viewModel.cancelEditingWorkDay()
                    } label: {
                        Text(TodayLocalization.Common.cancel)
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        viewModel.saveEditedWorkDay(modelContext: modelContext)
                        if viewModel.lastPersistenceError == nil {
                            onSaved()
                        }
                    } label: {
                        Text(TodayLocalization.Common.save)
                    }
                }
            }
        }
        .workBalanceEditorSheetFrame()
    }

    private var deleteButton: some View {
        DeleteWorkDayButton {
            if viewModel.deleteEditedDay(modelContext: modelContext) {
                onSaved()
            }
        }
    }

    @ViewBuilder
    private var editorContent: some View {
#if os(macOS)
        VStack(alignment: .leading, spacing: 16) {
            macOSEditorDatePicker(
                title: TodayLocalization.History.date,
                selection: $viewModel.draftDate,
                displayedComponents: [.date]
            )
            .disabled(!viewModel.canEditDate)
            .onChange(of: viewModel.draftDate) { _, _ in
                viewModel.refreshDraftForSelectedDate(modelContext: modelContext)
            }

            macOSEditorDatePicker(
                title: TodayLocalization.Today.checkInTime,
                selection: $viewModel.draftCheckIn,
                displayedComponents: [.hourAndMinute]
            )

            macOSEditorDatePicker(
                title: TodayLocalization.Today.checkOutTime,
                selection: $viewModel.draftCheckOut,
                displayedComponents: [.hourAndMinute]
            )

            LabeledContent {
                Stepper(value: $viewModel.draftLunchBreakMinutes, in: 0...180, step: 5) {
                    Text(viewModel.draftLunchBreakText)
                        .foregroundStyle(.secondary)
                }
                .frame(width: 160, alignment: .trailing)
            } label: {
                Text(TodayLocalization.Today.lunchBreak)
            }

            if viewModel.canEditFlexibleDay {
                Toggle(
                    TodayLocalization.Today.flexibleDay,
                    isOn: $viewModel.draftIsFlexibleDay
                )
            }

            if viewModel.canDeleteEditedDay {
                deleteButton
            }
        }
        .padding(24)
#else
        Form {
            Section {
                DatePicker(
                    selection: $viewModel.draftDate,
                    displayedComponents: [.date]
                ) {
                    Text(TodayLocalization.History.date)
                }
                .disabled(!viewModel.canEditDate)
                .onChange(of: viewModel.draftDate) { _, _ in
                    viewModel.refreshDraftForSelectedDate(modelContext: modelContext)
                }
            }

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

            Section {
                Stepper(value: $viewModel.draftLunchBreakMinutes, in: 0...180, step: 5) {
                    HStack {
                        Text(TodayLocalization.Today.lunchBreak)
                        Spacer()
                        Text(viewModel.draftLunchBreakText)
                            .foregroundStyle(.secondary)
                    }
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

            if viewModel.canDeleteEditedDay {
                Section {
                    deleteButton
                }
            }
        }
#endif
    }

#if os(macOS)
    private func macOSEditorDatePicker(
        title: LocalizedStringKey,
        selection: Binding<Date>,
        displayedComponents: DatePickerComponents
    ) -> some View {
        LabeledContent {
            DatePicker(
                "",
                selection: selection,
                displayedComponents: displayedComponents
            )
            .labelsHidden()
            .frame(width: 160, alignment: .trailing)
        } label: {
            Text(title)
        }
    }
#endif
}

private extension View {
    @ViewBuilder
    func workBalanceEditorSheetFrame() -> some View {
#if os(macOS)
        self.frame(minWidth: 520, idealWidth: 560, minHeight: 320, idealHeight: 360)
#else
        self
#endif
    }

    @ViewBuilder
    func workBalanceDeleteConfirmationFrame() -> some View {
#if os(macOS)
        self.frame(minWidth: 420, idealWidth: 460, minHeight: 220, idealHeight: 260)
#else
        self.presentationDetents([.height(260), .medium])
#endif
    }
}

private struct HistorySummaryCard: View {
    let title: LocalizedStringKey
    let value: String
    let systemImage: String
    var valueStyle: Color = .primary

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: systemImage)
                .foregroundStyle(.secondary)

            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: 34, alignment: .topLeading)

            Text(value)
                .font(.title3.weight(.semibold))
                .foregroundStyle(valueStyle)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding()
        .frame(maxWidth: .infinity, minHeight: 134, alignment: .leading)
        .background(Self.cardBackground, in: RoundedRectangle(cornerRadius: 8))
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
}

private struct HistoryWorkDayRowView: View {
    let row: HistoryWorkDayRow

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(row.dateText)
                    .font(.headline)

                Spacer()

                if let dailyBalanceText = row.dailyBalanceText {
                    Text(dailyBalanceText)
                        .font(.headline)
                        .foregroundStyle(dailyBalanceStyle)
                }
            }

            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
                GridRow {
                    HistoryMetricView(
                        title: TodayLocalization.History.checkIn,
                        value: row.checkInText
                    )

                    HistoryMetricView(
                        title: TodayLocalization.History.checkOut,
                        value: row.checkOutText
                    )
                }

                GridRow {
                    HistoryMetricView(
                        title: TodayLocalization.History.workedTime,
                        value: row.workedTimeText
                    )
                }
            }
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }

    private var dailyBalanceStyle: Color {
        guard let dailyBalance = row.dailyBalance else {
            return .secondary
        }

        return balanceStyle(for: dailyBalance)
    }

    private func balanceStyle(for balance: TimeInterval) -> Color {
        if balance > 0 {
            return .green
        } else if balance < 0 {
            return .red
        } else {
            return .secondary
        }
    }
}

private struct HistoryMetricView: View {
    let title: LocalizedStringKey
    let value: String?
    var valueStyle: Color = .primary

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)

            if let value {
                Text(value)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(valueStyle)
            } else {
                Text(TodayLocalization.Common.notSet)
                    .font(.subheadline.weight(.semibold))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview {
    HistoryView()
        .modelContainer(historyPreviewContainer)
}

@MainActor
private let historyPreviewContainer: ModelContainer = {
    let schema = Schema([WorkDay.self])
    let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: schema, configurations: [configuration])
    let calendar = Calendar.current
    let now = Date()

    func date(dayOffset: Int, hour: Int = 0, minute: Int = 0) -> Date {
        let day = calendar.date(byAdding: .day, value: dayOffset, to: now) ?? now
        let startOfDay = calendar.startOfDay(for: day)
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: startOfDay) ?? startOfDay
    }

    let workDays = [
        WorkDay(
            day: date(dayOffset: 0),
            checkIn: date(dayOffset: 0, hour: 8, minute: 45),
            checkOut: nil
        ),
        WorkDay(
            day: date(dayOffset: -1),
            checkIn: date(dayOffset: -1, hour: 8, minute: 30),
            checkOut: date(dayOffset: -1, hour: 17, minute: 15)
        ),
        WorkDay(
            day: date(dayOffset: -2),
            checkIn: date(dayOffset: -2, hour: 8, minute: 15),
            checkOut: date(dayOffset: -2, hour: 18, minute: 0)
        ),
        WorkDay(
            day: date(dayOffset: -3),
            checkIn: date(dayOffset: -3, hour: 9),
            checkOut: date(dayOffset: -3, hour: 16, minute: 45)
        )
    ]

    for workDay in workDays {
        container.mainContext.insert(workDay)
    }

    return container
}()
