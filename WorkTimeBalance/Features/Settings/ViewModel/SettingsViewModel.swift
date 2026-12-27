import Foundation
import Observation
import WidgetKit

@MainActor
@Observable
final class SettingsViewModel {
    var standardWorkdayMinutes: Int
    var defaultLunchBreakMinutes: Int
    var appLanguage: AppLanguage
    var timeFormat: TimeFormat
    var confirmsWorkDayDeletion: Bool
    var flexibleStartEnabled: Bool
    var flexibleDayEndTime: Date

    private let settingsStore: AppSettingsStore
    private let durationFormatter: DateComponentsFormatter

    init(settingsStore: AppSettingsStore? = nil) {
        let settingsStore = settingsStore ?? AppSettingsStore()
        self.settingsStore = settingsStore
        self.standardWorkdayMinutes = Int(settingsStore.standardWorkdayDuration / 60)
        self.defaultLunchBreakMinutes = Int(settingsStore.defaultLunchBreakDuration / 60)
        self.appLanguage = settingsStore.appLanguage
        self.timeFormat = settingsStore.timeFormat
        self.confirmsWorkDayDeletion = settingsStore.confirmsWorkDayDeletion
        self.flexibleStartEnabled = settingsStore.flexibleStartEnabled
        self.flexibleDayEndTime = Self.date(
            fromMinutes: settingsStore.flexibleDayEndMinutes,
            calendar: .current
        )

        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.hour, .minute]
        formatter.unitsStyle = .abbreviated
        formatter.maximumUnitCount = 2
        formatter.zeroFormattingBehavior = .pad
        self.durationFormatter = formatter
        refreshFormatterLocale()
    }

    var standardWorkdayText: String {
        formattedDuration(TimeInterval(standardWorkdayMinutes * 60))
    }

    var defaultLunchBreakText: String {
        formattedDuration(TimeInterval(defaultLunchBreakMinutes * 60))
    }

    func updateStandardWorkdayMinutes(_ minutes: Int) {
        standardWorkdayMinutes = clamped(minutes, minimum: 60, maximum: 16 * 60)
        settingsStore.setStandardWorkdayDuration(TimeInterval(standardWorkdayMinutes * 60))
    }

    func updateDefaultLunchBreakMinutes(_ minutes: Int) {
        defaultLunchBreakMinutes = clamped(minutes, minimum: 0, maximum: 3 * 60)
        settingsStore.setDefaultLunchBreakDuration(TimeInterval(defaultLunchBreakMinutes * 60))
    }

    func updateAppLanguage(_ language: AppLanguage) {
        appLanguage = language
        settingsStore.setAppLanguage(language)
        refreshFormatterLocale()
        WidgetCenter.shared.reloadTimelines(ofKind: WorkBalanceWidgetKind.today)
    }

    func updateTimeFormat(_ timeFormat: TimeFormat) {
        self.timeFormat = timeFormat
        settingsStore.setTimeFormat(timeFormat)
        WidgetCenter.shared.reloadTimelines(ofKind: WorkBalanceWidgetKind.today)
    }

    func updateConfirmsWorkDayDeletion(_ confirmsDeletion: Bool) {
        confirmsWorkDayDeletion = confirmsDeletion
        settingsStore.setConfirmsWorkDayDeletion(confirmsDeletion)
    }

    func updateFlexibleStartEnabled(_ isEnabled: Bool) {
        flexibleStartEnabled = isEnabled
        settingsStore.setFlexibleStartEnabled(isEnabled)
        WidgetCenter.shared.reloadTimelines(ofKind: WorkBalanceWidgetKind.today)
    }

    func updateFlexibleDayEndTime(_ date: Date) {
        flexibleDayEndTime = date
        let components = Calendar.current.dateComponents([.hour, .minute], from: date)
        let minutes = (components.hour ?? 0) * 60 + (components.minute ?? 0)
        settingsStore.setFlexibleDayEndMinutes(minutes)
        WidgetCenter.shared.reloadTimelines(ofKind: WorkBalanceWidgetKind.today)
    }

    private func clamped(_ value: Int, minimum: Int, maximum: Int) -> Int {
        min(max(value, minimum), maximum)
    }

    private func formattedDuration(_ duration: TimeInterval) -> String {
        durationFormatter.string(from: duration) ?? ""
    }

    private func refreshFormatterLocale() {
        var calendar = Calendar.current
        calendar.locale = appLanguage.locale ?? .current
        durationFormatter.calendar = calendar
    }

    private static func date(fromMinutes minutes: Int, calendar: Calendar) -> Date {
        calendar.date(
            bySettingHour: minutes / 60,
            minute: minutes % 60,
            second: 0,
            of: Date()
        ) ?? Date()
    }
}
