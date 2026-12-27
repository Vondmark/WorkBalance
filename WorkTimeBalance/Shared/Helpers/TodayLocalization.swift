import SwiftUI

enum TodayLocalization {
    enum Common {
        static let back: LocalizedStringKey = "common.back"
        static let cancel: LocalizedStringKey = "common.cancel"
        static let notSet: LocalizedStringKey = "common.notSet"
        static let save: LocalizedStringKey = "common.save"
    }

    enum BulkMissing {
        static let title: LocalizedStringKey = "bulkMissing.title"
        static let startDate: LocalizedStringKey = "bulkMissing.startDate"
        static let startDateFooter: LocalizedStringKey = "bulkMissing.startDateFooter"
        static let missingDaysSection: LocalizedStringKey = "bulkMissing.section.missingDays"
        static let emptyTitle: LocalizedStringKey = "bulkMissing.empty.title"
        static let emptyMessage: LocalizedStringKey = "bulkMissing.empty.message"
        static let selectAll: LocalizedStringKey = "bulkMissing.selectAll"
        static let deselectAll: LocalizedStringKey = "bulkMissing.deselectAll"
        static let applyTimeToAll: LocalizedStringKey = "bulkMissing.applyTimeToAll"
        static let moreActions: LocalizedStringKey = "bulkMissing.moreActions"
    }

    enum History {
        static let title: LocalizedStringKey = "history.title"
        static let addWorkday: LocalizedStringKey = "history.addWorkday"
        static let totalWorkedTime: LocalizedStringKey = "history.totalWorkedTime"
        static let averageTimeAtWork: LocalizedStringKey = "history.averageTimeAtWork"
        static let monthlyBalance: LocalizedStringKey = "history.monthlyBalance"
        static let workdaysSection: LocalizedStringKey = "history.section.workdays"
        static let emptyState: LocalizedStringKey = "history.emptyState"
        static let editPlaceholderTitle: LocalizedStringKey = "history.editPlaceholder.title"
        static let editPlaceholderMessage: LocalizedStringKey = "history.editPlaceholder.message"
        static let deleteConfirmationTitle: LocalizedStringKey = "history.deleteConfirmation.title"
        static let deleteConfirmationMessage: LocalizedStringKey = "history.deleteConfirmation.message"
        static let deleteConfirmationAction: LocalizedStringKey = "history.deleteConfirmation.action"
        static let skipDeleteConfirmation: LocalizedStringKey = "history.deleteConfirmation.skipNextTimes"
        static let date: LocalizedStringKey = "history.row.date"
        static let checkIn: LocalizedStringKey = "history.row.checkIn"
        static let checkOut: LocalizedStringKey = "history.row.checkOut"
        static let workedTime: LocalizedStringKey = "history.row.workedTime"
        static let dailyBalance: LocalizedStringKey = "history.row.dailyBalance"

        enum DisplayMode {
            static let list: LocalizedStringKey = "history.displayMode.list"
            static let calendar: LocalizedStringKey = "history.displayMode.calendar"
        }

        enum Calendar {
            static let previousMonth: LocalizedStringKey = "history.calendar.previousMonth"
            static let nextMonth: LocalizedStringKey = "history.calendar.nextMonth"
            static let addDay: LocalizedStringKey = "history.calendar.addDay"
            static let editDay: LocalizedStringKey = "history.calendar.editDay"
            static let emptyDay: LocalizedStringKey = "history.calendar.emptyDay"
            static let emptyStatus: LocalizedStringKey = "history.calendar.status.empty"
            static let partialStatus: LocalizedStringKey = "history.calendar.status.partial"
            static let completeStatus: LocalizedStringKey = "history.calendar.status.complete"
        }
    }

    enum Settings {
        static let title: LocalizedStringKey = "settings.title"
        static let appLanguage: LocalizedStringKey = "settings.appLanguage"
        static let appLanguageFooter: LocalizedStringKey = "settings.appLanguageFooter"
        static let timeFormat: LocalizedStringKey = "settings.timeFormat"
        static let timeFormatFooter: LocalizedStringKey = "settings.timeFormatFooter"
        static let standardWorkdayDuration: LocalizedStringKey = "settings.standardWorkdayDuration"
        static let standardWorkdayFooter: LocalizedStringKey = "settings.standardWorkdayFooter"
        static let defaultLunchBreakDuration: LocalizedStringKey = "settings.defaultLunchBreakDuration"
        static let defaultLunchBreakFooter: LocalizedStringKey = "settings.defaultLunchBreakFooter"
        static let confirmWorkDayDeletion: LocalizedStringKey = "settings.confirmWorkDayDeletion"
        static let confirmWorkDayDeletionFooter: LocalizedStringKey = "settings.confirmWorkDayDeletionFooter"
        static let flexibleStart: LocalizedStringKey = "settings.flexibleStart"
        static let flexibleDayEndTime: LocalizedStringKey = "settings.flexibleDayEndTime"
        static let flexibleStartFooter: LocalizedStringKey = "settings.flexibleStartFooter"

        static func title(for language: AppLanguage) -> LocalizedStringKey {
            switch language {
            case .system:
                "settings.language.system"
            case .english:
                "settings.language.english"
            case .ukrainian:
                "settings.language.ukrainian"
            }
        }
    }

    enum Today {
        static let title: LocalizedStringKey = "today.title"
        static let statusTitle: LocalizedStringKey = "today.status.title"
        static let checkInTime: LocalizedStringKey = "today.checkInTime"
        static let checkOutTime: LocalizedStringKey = "today.checkOutTime"
        static let workedTime: LocalizedStringKey = "today.workedTime"
        static let remainingTime: LocalizedStringKey = "today.remainingTime"
        static let recommendedLeaveTime: LocalizedStringKey = "today.recommendedLeaveTime"
        static let balanceAdjustedLeaveTime: LocalizedStringKey = "today.balanceAdjustedLeaveTime"
        static let monthlyBalance: LocalizedStringKey = "today.monthlyBalance"
        static let lunchBreak: LocalizedStringKey = "today.lunchBreak"
        static let standardWorkday: LocalizedStringKey = "today.standardWorkday"
        static let summarySection: LocalizedStringKey = "today.section.summary"
        static let scheduleSection: LocalizedStringKey = "today.section.schedule"
        static let settingsSection: LocalizedStringKey = "today.section.settings"
        static let flexibleDay: LocalizedStringKey = "today.flexibleDay"
        static let flexibleDayFooter: LocalizedStringKey = "today.flexibleDayFooter"

        enum Edit {
            static let title: LocalizedStringKey = "today.edit.title"
            static let deleteDay: LocalizedStringKey = "today.edit.deleteDay"
        }

        enum Actions {
            static let checkIn: LocalizedStringKey = "today.actions.checkIn"
            static let checkOut: LocalizedStringKey = "today.actions.checkOut"
            static let editToday: LocalizedStringKey = "today.actions.editToday"
            static let undoCheckOut: LocalizedStringKey = "today.actions.undoCheckOut"
        }

        static func status(_ status: TodayStatus) -> LocalizedStringKey {
            switch status {
            case .notCheckedIn:
                "today.status.notCheckedIn"
            case .checkedIn:
                "today.status.checkedIn"
            case .checkedOut:
                "today.status.checkedOut"
            }
        }
    }
}
