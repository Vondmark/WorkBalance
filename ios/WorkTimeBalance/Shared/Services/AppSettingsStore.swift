import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case english
    case ukrainian

    var id: String {
        rawValue
    }

    var locale: Locale? {
        switch self {
        case .system:
            nil
        case .english:
            Locale(identifier: "en")
        case .ukrainian:
            Locale(identifier: "uk")
        }
    }

    var languageCode: String? {
        switch self {
        case .system:
            nil
        case .english:
            "en"
        case .ukrainian:
            "uk"
        }
    }
}

enum TimeFormat: String, CaseIterable, Identifiable {
    case twelveHour
    case twentyFourHour

    var id: String { rawValue }

    var dateFormat: String {
        switch self {
        case .twelveHour: "h:mm a"
        case .twentyFourHour: "HH:mm"
        }
    }

    var title: String {
        switch self {
        case .twelveHour: "12h"
        case .twentyFourHour: "24h"
        }
    }

    func locale(overriding locale: Locale) -> Locale {
        var components = Locale.Components(locale: locale)
        components.hourCycle = switch self {
        case .twelveHour: .oneToTwelve
        case .twentyFourHour: .zeroToTwentyThree
        }
        return Locale(components: components)
    }
}

final class AppSettingsStore {
    private enum Keys {
        static let standardWorkdayDuration = "settings.standardWorkdayDuration"
        static let defaultLunchBreakDuration = "settings.defaultLunchBreakDuration"
        static let appLanguage = "settings.appLanguage"
        static let timeFormat = "settings.timeFormat"
        static let confirmsWorkDayDeletion = "settings.confirmsWorkDayDeletion"
        static let flexibleStartEnabled = "settings.flexibleStartEnabled"
        static let flexibleDayEndMinutes = "settings.flexibleDayEndMinutes"
    }

    static let appLanguageKey = Keys.appLanguage
    static let timeFormatKey = Keys.timeFormat

    static var sharedUserDefaults: UserDefaults {
        UserDefaults(suiteName: WorkBalanceAppGroup.identifier) ?? .standard
    }

    private let userDefaults: UserDefaults

    init(userDefaults: UserDefaults? = nil) {
        self.userDefaults = userDefaults ?? Self.sharedUserDefaults
    }

    var standardWorkdayDuration: TimeInterval {
        guard userDefaults.object(forKey: Keys.standardWorkdayDuration) != nil else {
            return WorkBalanceDefaults.standardWorkdayDuration
        }

        return Self.validStandardWorkdayDuration(userDefaults.double(forKey: Keys.standardWorkdayDuration))
    }

    var defaultLunchBreakDuration: TimeInterval {
        guard userDefaults.object(forKey: Keys.defaultLunchBreakDuration) != nil else {
            return WorkBalanceDefaults.defaultLunchBreakDuration
        }

        return Self.validLunchBreakDuration(userDefaults.double(forKey: Keys.defaultLunchBreakDuration))
    }

    var appLanguage: AppLanguage {
        guard
            let rawValue = userDefaults.string(forKey: Keys.appLanguage),
            let language = AppLanguage(rawValue: rawValue)
        else {
            return .system
        }

        return language
    }

    var timeFormat: TimeFormat {
        guard
            let rawValue = userDefaults.string(forKey: Keys.timeFormat),
            let timeFormat = TimeFormat(rawValue: rawValue)
        else {
            return .twentyFourHour
        }

        return timeFormat
    }

    var confirmsWorkDayDeletion: Bool {
        guard userDefaults.object(forKey: Keys.confirmsWorkDayDeletion) != nil else {
            return true
        }

        return userDefaults.bool(forKey: Keys.confirmsWorkDayDeletion)
    }

    var flexibleStartEnabled: Bool {
        userDefaults.bool(forKey: Keys.flexibleStartEnabled)
    }

    var flexibleDayEndMinutes: Int {
        guard userDefaults.object(forKey: Keys.flexibleDayEndMinutes) != nil else {
            return WorkBalanceDefaults.flexibleDayEndMinutes
        }

        return Self.validFlexibleDayEndMinutes(userDefaults.integer(forKey: Keys.flexibleDayEndMinutes))
    }

    func setStandardWorkdayDuration(_ duration: TimeInterval) {
        userDefaults.set(Self.validStandardWorkdayDuration(duration), forKey: Keys.standardWorkdayDuration)
    }

    func setDefaultLunchBreakDuration(_ duration: TimeInterval) {
        userDefaults.set(Self.validLunchBreakDuration(duration), forKey: Keys.defaultLunchBreakDuration)
    }

    func setAppLanguage(_ language: AppLanguage) {
        userDefaults.set(language.rawValue, forKey: Keys.appLanguage)
    }

    func setTimeFormat(_ timeFormat: TimeFormat) {
        userDefaults.set(timeFormat.rawValue, forKey: Keys.timeFormat)
    }

    func setConfirmsWorkDayDeletion(_ confirmsDeletion: Bool) {
        userDefaults.set(confirmsDeletion, forKey: Keys.confirmsWorkDayDeletion)
    }

    func setFlexibleStartEnabled(_ isEnabled: Bool) {
        userDefaults.set(isEnabled, forKey: Keys.flexibleStartEnabled)
    }

    func setFlexibleDayEndMinutes(_ minutes: Int) {
        userDefaults.set(Self.validFlexibleDayEndMinutes(minutes), forKey: Keys.flexibleDayEndMinutes)
    }

    static func validStandardWorkdayDuration(_ duration: TimeInterval) -> TimeInterval {
        min(max(duration, 60 * 60), 16 * 60 * 60)
    }

    static func validLunchBreakDuration(_ duration: TimeInterval) -> TimeInterval {
        min(max(duration, 0), 3 * 60 * 60)
    }

    static func validFlexibleDayEndMinutes(_ minutes: Int) -> Int {
        min(max(minutes, 0), (24 * 60) - 1)
    }
}
