import Foundation
import Observation
import SwiftData
import WidgetKit

struct BulkMissingWorkDayRow: Identifiable, Hashable {
    let id: Date
    let day: Date
    let dateText: String
    let weekdayText: String
    var isSelected: Bool
    var checkIn: Date
    var checkOut: Date
}

@MainActor
@Observable
final class BulkMissingWorkDaysViewModel {
    var startDate: Date
    var rows: [BulkMissingWorkDayRow] = []
    var lastPersistenceError: Error?

    private let calendar: Calendar
    private let dateProvider: () -> Date
    private let settingsStore: AppSettingsStore
    private let workTimeCalculator: WorkTimeCalculator
    private let dateFormatter: DateFormatter
    private let weekdayFormatter: DateFormatter
    private let durationFormatter: DateComponentsFormatter

    init(
        calendar: Calendar = .current,
        dateProvider: @escaping () -> Date = Date.init,
        settingsStore: AppSettingsStore? = nil,
        workTimeCalculator: WorkTimeCalculator? = nil
    ) {
        let settingsStore = settingsStore ?? AppSettingsStore()
        self.calendar = calendar
        self.dateProvider = dateProvider
        self.settingsStore = settingsStore
        self.workTimeCalculator = workTimeCalculator ?? WorkTimeCalculator()

        let today = calendar.startOfDay(for: dateProvider())
        self.startDate = calendar.dateInterval(of: .month, for: today)?.start ?? today

        let dateFormatter = DateFormatter()
        dateFormatter.dateStyle = .medium
        dateFormatter.timeStyle = .none
        self.dateFormatter = dateFormatter

        let weekdayFormatter = DateFormatter()
        weekdayFormatter.dateFormat = "EEEE"
        self.weekdayFormatter = weekdayFormatter

        let durationFormatter = DateComponentsFormatter()
        durationFormatter.allowedUnits = [.hour, .minute]
        durationFormatter.unitsStyle = .abbreviated
        durationFormatter.maximumUnitCount = 2
        durationFormatter.zeroFormattingBehavior = .pad
        self.durationFormatter = durationFormatter

        refreshFormatterLocale()
    }

    var selectedRowsCount: Int {
        rows.filter(\.isSelected).count
    }

    var hasSelectedRows: Bool {
        selectedRowsCount > 0
    }

    var areAllRowsSelected: Bool {
        !rows.isEmpty && rows.allSatisfy(\.isSelected)
    }

    var saveButtonTitle: String {
        let format = localizedString(forKey: "bulkMissing.saveButton")
        return String(format: format, locale: settingsStore.appLanguage.locale ?? .current, selectedRowsCount)
    }

    func loadMissingWorkDays(modelContext: ModelContext) {
        do {
            refreshFormatterLocale()
            rows = try missingRows(modelContext: modelContext)
            lastPersistenceError = nil
        } catch {
            lastPersistenceError = error
        }
    }

    func setAllRowsSelected(_ isSelected: Bool) {
        for index in rows.indices {
            rows[index].isSelected = isSelected
        }
    }

    func applyFirstSelectedTimesToAll() {
        guard let template = rows.first(where: { $0.isSelected }) ?? rows.first else {
            return
        }

        for index in rows.indices {
            rows[index].checkIn = mergedDate(day: rows[index].day, time: template.checkIn)
            rows[index].checkOut = mergedDate(day: rows[index].day, time: template.checkOut)
        }
    }

    func saveSelectedRows(modelContext: ModelContext) -> Bool {
        do {
            let selectedRows = rows.filter(\.isSelected)
            let service = makeWorkDayService(modelContext: modelContext)
            for row in selectedRows {
                _ = try service.updateWorkDay(
                    for: row.day,
                    checkIn: mergedDate(day: row.day, time: row.checkIn),
                    checkOut: mergedDate(day: row.day, time: row.checkOut),
                    lunchBreakDuration: settingsStore.defaultLunchBreakDuration
                )
            }
            loadMissingWorkDays(modelContext: modelContext)
            reloadTodayWidget()
            lastPersistenceError = nil
            return true
        } catch {
            lastPersistenceError = error
            return false
        }
    }

    func workedTimeText(for row: BulkMissingWorkDayRow) -> String {
        formattedDuration(
            workTimeCalculator.workedTime(
                checkIn: row.checkIn,
                checkOut: row.checkOut,
                lunchBreakDuration: settingsStore.defaultLunchBreakDuration
            )
        )
    }

    private func missingRows(modelContext: ModelContext) throws -> [BulkMissingWorkDayRow] {
        let normalizedStartDate = calendar.startOfDay(for: startDate)
        let today = calendar.startOfDay(for: dateProvider())
        guard normalizedStartDate <= today,
              let fetchEndDate = calendar.date(byAdding: .day, value: 1, to: today) else {
            return []
        }

        let repository = WorkDayRepository(modelContext: modelContext, calendar: calendar)
        let existingWorkDays = try repository.workDays(from: normalizedStartDate, to: fetchEndDate)
        var workDaysByDay: [Date: WorkDay] = [:]
        for workDay in existingWorkDays {
            let day = calendar.startOfDay(for: workDay.day)
            workDaysByDay[day] = workDaysByDay[day] ?? workDay
        }

        var result: [BulkMissingWorkDayRow] = []
        var day = normalizedStartDate
        while day <= today {
            if !calendar.isDateInWeekend(day) {
                let existingWorkDay = workDaysByDay[day]
                if existingWorkDay?.checkIn == nil || existingWorkDay?.checkOut == nil {
                    result.append(row(for: day, existingWorkDay: existingWorkDay))
                }
            }

            guard let nextDay = calendar.date(byAdding: .day, value: 1, to: day) else {
                break
            }
            day = nextDay
        }

        return result
    }

    private func row(for day: Date, existingWorkDay: WorkDay?) -> BulkMissingWorkDayRow {
        let checkIn = existingWorkDay?.checkIn ?? defaultManualCheckIn(for: day)
        let checkOut = existingWorkDay?.checkOut ?? defaultCheckOut(for: checkIn)

        return BulkMissingWorkDayRow(
            id: day,
            day: day,
            dateText: dateFormatter.string(from: day),
            weekdayText: weekdayFormatter.string(from: day),
            isSelected: true,
            checkIn: checkIn,
            checkOut: checkOut
        )
    }

    private func makeWorkDayService(modelContext: ModelContext) -> WorkDayService {
        let repository = WorkDayRepository(modelContext: modelContext, calendar: calendar)
        return WorkDayService(
            repository: repository,
            calendar: calendar,
            defaultLunchBreakDuration: settingsStore.defaultLunchBreakDuration
        )
    }

    private func defaultManualCheckIn(for day: Date) -> Date {
        calendar.date(bySettingHour: 8, minute: 30, second: 0, of: calendar.startOfDay(for: day)) ?? day
    }

    private func defaultCheckOut(for checkIn: Date) -> Date {
        workTimeCalculator.recommendedLeaveTime(
            checkIn: checkIn,
            lunchBreakDuration: settingsStore.defaultLunchBreakDuration,
            standardDuration: settingsStore.standardWorkdayDuration
        ) ?? checkIn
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

    private func formattedDuration(_ duration: TimeInterval) -> String {
        durationFormatter.string(from: max(0, duration)) ?? ""
    }

    private func localizedString(forKey key: String) -> String {
        guard let languageCode = settingsStore.appLanguage.languageCode,
              let path = Bundle.main.path(forResource: languageCode, ofType: "lproj"),
              let bundle = Bundle(path: path) else {
            return Bundle.main.localizedString(forKey: key, value: nil, table: nil)
        }

        return bundle.localizedString(forKey: key, value: nil, table: nil)
    }

    private func refreshFormatterLocale() {
        let locale = settingsStore.appLanguage.locale ?? .current
        var localizedCalendar = Calendar.current
        localizedCalendar.locale = locale
        dateFormatter.locale = locale
        weekdayFormatter.locale = locale
        durationFormatter.calendar = localizedCalendar
    }

    private func reloadTodayWidget() {
        WidgetCenter.shared.reloadTimelines(ofKind: WorkBalanceWidgetKind.today)
    }
}
