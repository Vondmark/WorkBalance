import Foundation
import Observation
import SwiftData
import WidgetKit

struct HistoryWorkDayRow: Identifiable, Hashable {
    let id: PersistentIdentifier
    let day: Date
    let dateText: String
    let checkInText: String?
    let checkOutText: String?
    let workedTimeText: String
    let dailyBalance: TimeInterval?
    let dailyBalanceText: String?
    let isFlexibleDay: Bool
}

struct HistoryCalendarDay: Identifiable, Hashable {
    enum Status: Hashable {
        case empty
        case partial
        case complete(balance: TimeInterval?)
    }

    let id: Date
    let day: Date
    let dateText: String
    let dayNumberText: String
    let row: HistoryWorkDayRow?
    let status: Status
    let isToday: Bool
}

@MainActor
@Observable
final class HistoryViewModel {
    var monthTitle = ""
    var totalWorkedTimeText = ""
    var averageTimeAtWorkText = ""
    var monthlyBalance: TimeInterval = 0
    var monthlyBalanceText = ""
    var rows: [HistoryWorkDayRow] = []
    var calendarDays: [HistoryCalendarDay] = []
    var selectedCalendarDay: HistoryCalendarDay?
    var calendarLeadingBlankDays = 0
    var weekdaySymbols: [String] = []
    var isEditingWorkDay = false
    private var editedDay: Date?
    var canDeleteEditedDay: Bool {
        editedDay != nil
    }
    var canEditDate = false
    var editorTitle = ""
    var draftDate = Date()
    var draftCheckIn = Date()
    var draftCheckOut = Date()
    var draftLunchBreakMinutes = Int(WorkBalanceDefaults.defaultLunchBreakDuration / 60)
    var draftIsFlexibleDay = false
    var draftFlexibleDayEndTime: Date?
    var lastPersistenceError: Error?

    var draftLunchBreakText: String {
        formattedDuration(TimeInterval(max(0, draftLunchBreakMinutes) * 60))
    }

    var canEditFlexibleDay: Bool {
        settingsStore.flexibleStartEnabled || draftIsFlexibleDay
    }

    private let calendar: Calendar
    private let dateProvider: () -> Date
    private var displayedMonthStart: Date
    private let workTimeCalculator: WorkTimeCalculator
    private let statisticsCalculator: StatisticsCalculator
    private let settingsStore: AppSettingsStore
    private let durationFormatter: DateComponentsFormatter
    private let monthFormatter: DateFormatter
    private let dateFormatter: DateFormatter
    private let dayNumberFormatter: DateFormatter
    private let timeFormatter: DateFormatter

    init(
        calendar: Calendar = .current,
        dateProvider: @escaping () -> Date = Date.init,
        workTimeCalculator: WorkTimeCalculator? = nil,
        statisticsCalculator: StatisticsCalculator? = nil,
        settingsStore: AppSettingsStore? = nil
    ) {
        let settingsStore = settingsStore ?? AppSettingsStore()
        self.calendar = calendar
        self.dateProvider = dateProvider
        let today = calendar.startOfDay(for: dateProvider())
        self.displayedMonthStart = calendar.dateInterval(of: .month, for: today)?.start ?? today
        self.workTimeCalculator = workTimeCalculator ?? WorkTimeCalculator()
        self.statisticsCalculator = statisticsCalculator ?? StatisticsCalculator()
        self.settingsStore = settingsStore

        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.hour, .minute]
        formatter.unitsStyle = .abbreviated
        formatter.maximumUnitCount = 2
        formatter.zeroFormattingBehavior = .pad
        self.durationFormatter = formatter

        let monthFormatter = DateFormatter()
        monthFormatter.dateFormat = "LLLL yyyy"
        self.monthFormatter = monthFormatter

        let dateFormatter = DateFormatter()
        dateFormatter.dateStyle = .medium
        dateFormatter.timeStyle = .none
        self.dateFormatter = dateFormatter

        let dayNumberFormatter = DateFormatter()
        dayNumberFormatter.dateFormat = "d"
        self.dayNumberFormatter = dayNumberFormatter

        let timeFormatter = DateFormatter()
        timeFormatter.dateStyle = .none
        timeFormatter.timeStyle = .short
        self.timeFormatter = timeFormatter

        refreshFormatterLocale()
    }

    func loadCurrentMonth(modelContext: ModelContext) {
        do {
            refreshFormatterLocale()
            let monthInterval = try currentMonthInterval()
            let repository = WorkDayRepository(modelContext: modelContext, calendar: calendar)
            let workDays = try repository.workDays(from: monthInterval.start, to: monthInterval.end)
            apply(workDays: workDays, monthStart: monthInterval.start)
            lastPersistenceError = nil
        } catch {
            lastPersistenceError = error
        }
    }

    func showPreviousMonth(modelContext: ModelContext) {
        moveDisplayedMonth(by: -1, modelContext: modelContext)
    }

    func showNextMonth(modelContext: ModelContext) {
        moveDisplayedMonth(by: 1, modelContext: modelContext)
    }

    func selectCalendarDay(_ day: Date) {
        selectedCalendarDay = calendarDays.first { calendar.isDate($0.day, inSameDayAs: day) }
    }

    func beginEditingSelectedCalendarDay(modelContext: ModelContext) {
        guard let selectedCalendarDay else {
            return
        }

        beginEditing(day: selectedCalendarDay.day, modelContext: modelContext)
    }

    func beginAddingWorkDay() {
        editedDay = nil
        canEditDate = true
        draftDate = calendar.startOfDay(for: dateProvider())
        draftCheckIn = defaultManualCheckIn(for: draftDate)
        draftCheckOut = defaultManualCheckOut(for: draftDate)
        draftLunchBreakMinutes = Int(settingsStore.defaultLunchBreakDuration / 60)
        draftIsFlexibleDay = false
        draftFlexibleDayEndTime = configuredFlexibleDayEndTime(for: draftDate)
        editorTitle = dateFormatter.string(from: draftDate)
        isEditingWorkDay = true
    }

    func beginEditing(row: HistoryWorkDayRow, modelContext: ModelContext) {
        beginEditing(day: row.day, modelContext: modelContext)
    }

    func beginEditing(day: Date, modelContext: ModelContext) {
        do {
            let repository = WorkDayRepository(modelContext: modelContext, calendar: calendar)
            let workDay = try repository.workDay(for: day)
            configureEditor(for: workDay, fallbackDate: day, canEditDate: false)
            lastPersistenceError = nil
        } catch {
            lastPersistenceError = error
        }
    }

    func refreshDraftForSelectedDate(modelContext: ModelContext) {
        guard canEditDate else {
            return
        }

        editedDay = nil
        do {
            let repository = WorkDayRepository(modelContext: modelContext, calendar: calendar)
            if let existingWorkDay = try repository.workDay(for: draftDate) {
                configureEditor(for: existingWorkDay, fallbackDate: draftDate, canEditDate: true)
            } else {
                draftDate = calendar.startOfDay(for: draftDate)
                draftCheckIn = defaultManualCheckIn(for: draftDate)
                draftCheckOut = defaultManualCheckOut(for: draftDate)
                draftIsFlexibleDay = false
                draftFlexibleDayEndTime = configuredFlexibleDayEndTime(for: draftDate)
                editorTitle = dateFormatter.string(from: draftDate)
            }
            lastPersistenceError = nil
        } catch {
            lastPersistenceError = error
        }
    }

    func cancelEditingWorkDay() {
        isEditingWorkDay = false
    }

    func saveEditedWorkDay(modelContext: ModelContext) {
        do {
            let service = makeWorkDayService(modelContext: modelContext)
            _ = try service.updateWorkDay(
                for: draftDate,
                checkIn: mergedDate(day: draftDate, time: draftCheckIn),
                checkOut: mergedDate(day: draftDate, time: draftCheckOut),
                lunchBreakDuration: TimeInterval(max(0, draftLunchBreakMinutes) * 60),
                isFlexibleDay: draftIsFlexibleDay,
                flexibleDayEndTime: draftIsFlexibleDay ? draftFlexibleDayEndTime : nil
            )
            isEditingWorkDay = false
            loadCurrentMonth(modelContext: modelContext)
            reloadTodayWidget()
            lastPersistenceError = nil
        } catch {
            lastPersistenceError = error
        }
    }

    func deleteEditedDay(modelContext: ModelContext) -> Bool {
        guard isEditingWorkDay, let editedDay,
              calendar.isDate(editedDay, inSameDayAs: draftDate),
              deleteWorkDays([editedDay], modelContext: modelContext) else {
            return false
        }
        self.editedDay = nil
        isEditingWorkDay = false
        return true
    }

    func deleteWorkDays(_ days: [Date], modelContext: ModelContext) -> Bool {
        do {
            let service = makeWorkDayService(modelContext: modelContext)
            for day in days {
                try service.deleteWorkDay(for: day)
            }
            loadCurrentMonth(modelContext: modelContext)
            reloadTodayWidget()
            lastPersistenceError = nil
            return true
        } catch {
            lastPersistenceError = error
            return false
        }
    }

    private func makeWorkDayService(modelContext: ModelContext) -> WorkDayService {
        let repository = WorkDayRepository(modelContext: modelContext, calendar: calendar)
        return WorkDayService(
            repository: repository,
            calendar: calendar,
            defaultLunchBreakDuration: settingsStore.defaultLunchBreakDuration
        )
    }

    private func configureEditor(for workDay: WorkDay?, fallbackDate: Date, canEditDate: Bool) {
        editedDay = workDay?.day
        let now = dateProvider()
        let day = workDay?.day ?? fallbackDate
        self.canEditDate = canEditDate
        draftDate = calendar.startOfDay(for: day)
        draftCheckIn = workDay?.checkIn ?? dayWithTime(from: now, on: draftDate)
        draftLunchBreakMinutes = Int((workDay?.lunchBreakDuration ?? settingsStore.defaultLunchBreakDuration) / 60)
        draftIsFlexibleDay = workDay?.isFlexibleDay ?? false
        draftFlexibleDayEndTime = workDay?.flexibleDayEndTime ?? configuredFlexibleDayEndTime(for: draftDate)
        draftCheckOut = workDay?.checkOut ?? defaultCheckOut(
            for: draftCheckIn,
            lunchBreakDuration: defaultDraftLunchBreakDuration,
            fallback: dayWithTime(from: now, on: draftDate)
        )
        editorTitle = dateFormatter.string(from: draftDate)
        isEditingWorkDay = true
    }

    private func apply(workDays: [WorkDay], monthStart: Date) {
        monthTitle = monthFormatter.string(from: monthStart)
        let standardDuration = settingsStore.standardWorkdayDuration
        totalWorkedTimeText = formattedDuration(statisticsCalculator.totalWorkedTime(
            for: workDays,
            standardDuration: standardDuration
        ))
        averageTimeAtWorkText = formattedDuration(statisticsCalculator.averageWorkedTime(
            for: workDays,
            standardDuration: standardDuration
        ))
        monthlyBalance = statisticsCalculator.accumulatedBalance(
            for: workDays,
            standardDuration: standardDuration
        )
        monthlyBalanceText = formattedSignedDuration(monthlyBalance)
        rows = workDays.map(row)
        calendarDays = makeCalendarDays(monthStart: monthStart, rows: rows)
        calendarLeadingBlankDays = leadingBlankDays(for: monthStart)
        weekdaySymbols = localizedWeekdaySymbols()
        selectedCalendarDay = selectedCalendarDay(for: calendarDays, previousSelection: selectedCalendarDay?.day)
    }

    private func makeCalendarDays(monthStart: Date, rows: [HistoryWorkDayRow]) -> [HistoryCalendarDay] {
        guard let range = calendar.range(of: .day, in: .month, for: monthStart) else {
            return []
        }

        var rowsByDay: [Date: HistoryWorkDayRow] = [:]
        for row in rows {
            let day = calendar.startOfDay(for: row.day)
            rowsByDay[day] = rowsByDay[day] ?? row
        }

        return range.compactMap { dayOffset in
            guard let day = calendar.date(byAdding: .day, value: dayOffset - 1, to: monthStart) else {
                return nil
            }

            let normalizedDay = calendar.startOfDay(for: day)
            let row = rowsByDay[normalizedDay]
            return HistoryCalendarDay(
                id: normalizedDay,
                day: normalizedDay,
                dateText: dateFormatter.string(from: normalizedDay),
                dayNumberText: dayNumberFormatter.string(from: normalizedDay),
                row: row,
                status: calendarStatus(for: row),
                isToday: calendar.isDateInToday(normalizedDay)
            )
        }
    }

    private func selectedCalendarDay(
        for calendarDays: [HistoryCalendarDay],
        previousSelection: Date?
    ) -> HistoryCalendarDay? {
        if let previousSelection,
           let selectedDay = calendarDays.first(where: { calendar.isDate($0.day, inSameDayAs: previousSelection) }) {
            return selectedDay
        }

        if let today = calendarDays.first(where: { calendar.isDate($0.day, inSameDayAs: dateProvider()) }) {
            return today
        }

        return calendarDays.first
    }

    private func calendarStatus(for row: HistoryWorkDayRow?) -> HistoryCalendarDay.Status {
        guard let row else {
            return .empty
        }

        if row.checkInText != nil && row.checkOutText != nil {
            return .complete(balance: row.dailyBalance)
        }

        return .partial
    }

    private func leadingBlankDays(for monthStart: Date) -> Int {
        let weekday = calendar.component(.weekday, from: monthStart)
        let firstWeekday = calendar.firstWeekday
        return (weekday - firstWeekday + 7) % 7
    }

    private func localizedWeekdaySymbols() -> [String] {
        let symbols = calendar.shortStandaloneWeekdaySymbols
        let firstIndex = max(0, calendar.firstWeekday - 1)
        return Array(symbols[firstIndex...] + symbols[..<firstIndex])
    }

    private func row(for workDay: WorkDay) -> HistoryWorkDayRow {
        let standardDuration = settingsStore.standardWorkdayDuration
        let workedTime = workTimeCalculator.workedTime(
            for: workDay,
            standardDuration: standardDuration
        )
        let dailyBalance: TimeInterval?
        let dailyBalanceText: String?
        if workDay.checkOut != nil {
            dailyBalance = workTimeCalculator.dailyBalance(
                for: workDay,
                standardDuration: standardDuration
            )
            dailyBalanceText = dailyBalance.map(formattedSignedDuration)
        } else {
            dailyBalance = nil
            dailyBalanceText = nil
        }

        return HistoryWorkDayRow(
            id: workDay.persistentModelID,
            day: workDay.day,
            dateText: dateFormatter.string(from: workDay.day),
            checkInText: formattedTime(workDay.checkIn),
            checkOutText: formattedTime(workDay.checkOut),
            workedTimeText: formattedDuration(workedTime),
            dailyBalance: dailyBalance,
            dailyBalanceText: dailyBalanceText,
            isFlexibleDay: workDay.isFlexibleDay
        )
    }

    private func currentMonthInterval() throws -> (start: Date, end: Date) {
        guard
            let monthInterval = calendar.dateInterval(of: .month, for: displayedMonthStart)
        else {
            throw HistoryViewModelError.monthIntervalUnavailable
        }

        displayedMonthStart = monthInterval.start
        return (monthInterval.start, monthInterval.end)
    }

    private func moveDisplayedMonth(by value: Int, modelContext: ModelContext) {
        guard let newMonth = calendar.date(byAdding: .month, value: value, to: displayedMonthStart) else {
            return
        }

        displayedMonthStart = newMonth
        selectedCalendarDay = nil
        loadCurrentMonth(modelContext: modelContext)
    }

    private func mergedDate(day: Date, time: Date) -> Date {
        let timeComponents = calendar.dateComponents([.hour, .minute], from: time)
        return calendar.date(
            bySettingHour: timeComponents.hour ?? 0,
            minute: timeComponents.minute ?? 0,
            second: 0,
            of: calendar.startOfDay(for: day)
        ) ?? day
    }

    private func dayWithTime(from time: Date, on day: Date) -> Date {
        mergedDate(day: day, time: time)
    }

    private func defaultManualCheckIn(for day: Date) -> Date {
        calendar.date(bySettingHour: 8, minute: 30, second: 0, of: calendar.startOfDay(for: day)) ?? day
    }

    private func defaultManualCheckOut(for day: Date) -> Date {
        calendar.date(bySettingHour: 17, minute: 15, second: 0, of: calendar.startOfDay(for: day)) ?? day
    }

    private func configuredFlexibleDayEndTime(for day: Date) -> Date {
        let minutes = settingsStore.flexibleDayEndMinutes
        return calendar.date(
            bySettingHour: minutes / 60,
            minute: minutes % 60,
            second: 0,
            of: calendar.startOfDay(for: day)
        ) ?? day
    }

    private func formattedTime(_ date: Date?) -> String? {
        guard let date else {
            return nil
        }

        return timeFormatter.string(from: date)
    }

    private func formattedDuration(_ duration: TimeInterval) -> String {
        durationFormatter.string(from: max(0, duration)) ?? ""
    }

    private var defaultDraftLunchBreakDuration: TimeInterval {
        TimeInterval(max(0, draftLunchBreakMinutes) * 60)
    }

    private func defaultCheckOut(
        for checkIn: Date?,
        lunchBreakDuration: TimeInterval,
        fallback: Date
    ) -> Date {
        workTimeCalculator.recommendedLeaveTime(
            checkIn: checkIn,
            lunchBreakDuration: lunchBreakDuration,
            standardDuration: settingsStore.standardWorkdayDuration
        ) ?? fallback
    }

    private func refreshFormatterLocale() {
        let locale = settingsStore.appLanguage.locale ?? .current
        var calendar = Calendar.current
        calendar.locale = locale
        durationFormatter.calendar = calendar
        monthFormatter.locale = locale
        dateFormatter.locale = locale
        dayNumberFormatter.locale = locale
        timeFormatter.locale = locale
        timeFormatter.dateFormat = settingsStore.timeFormat.dateFormat
    }

    private func reloadTodayWidget() {
        WidgetCenter.shared.reloadTimelines(ofKind: WorkBalanceWidgetKind.today)
    }

    private func formattedSignedDuration(_ duration: TimeInterval) -> String {
        let sign: String
        if duration > 0 {
            sign = "+"
        } else if duration < 0 {
            sign = "-"
        } else {
            sign = ""
        }

        return sign + formattedDuration(abs(duration))
    }
}

enum HistoryViewModelError: Error {
    case monthIntervalUnavailable
}
