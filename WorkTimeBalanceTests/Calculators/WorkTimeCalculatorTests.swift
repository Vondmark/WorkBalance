import Foundation
import Testing
@testable import WorkTimeBalance

struct WorkTimeCalculatorTests {
    private let calculator = WorkTimeCalculator()

    @Test func workedTimeSubtractsLunchBreak() {
        let checkIn = Date(timeIntervalSinceReferenceDate: 0)
        let checkOut = checkIn.addingTimeInterval((8 * 60 * 60) + (45 * 60))

        let workedTime = calculator.workedTime(
            checkIn: checkIn,
            checkOut: checkOut,
            lunchBreakDuration: WorkBalanceDefaults.defaultLunchBreakDuration
        )

        #expect(workedTime == WorkBalanceDefaults.standardWorkdayDuration)
    }

    @Test func workedTimeReturnsZeroWithoutCompleteDay() {
        let checkIn = Date(timeIntervalSinceReferenceDate: 0)

        let workedTime = calculator.workedTime(checkIn: checkIn, checkOut: nil)

        #expect(workedTime == 0)
    }

    @Test func recommendedLeaveTimeUsesStandardWorkdayAndLunchBreak() throws {
        let checkIn = Date(timeIntervalSinceReferenceDate: 0)

        let leaveTime = try #require(calculator.recommendedLeaveTime(checkIn: checkIn))

        #expect(leaveTime == checkIn.addingTimeInterval(
            WorkBalanceDefaults.standardWorkdayDuration + WorkBalanceDefaults.defaultLunchBreakDuration
        ))
    }

    @Test func recommendedLeaveTimeForEightThirtyCheckInIsFiveFifteen() throws {
        let calendar = Calendar(identifier: .gregorian)
        let checkIn = try #require(calendar.date(from: DateComponents(hour: 8, minute: 30)))
        let expectedLeaveTime = try #require(calendar.date(from: DateComponents(hour: 17, minute: 15)))

        let leaveTime = try #require(calculator.recommendedLeaveTime(checkIn: checkIn))

        #expect(leaveTime == expectedLeaveTime)
    }

    @Test func activeWorkedTimeDoesNotSubtractFutureLunchBreak() throws {
        let calendar = Calendar(identifier: .gregorian)
        let checkIn = try #require(calendar.date(from: DateComponents(hour: 8, minute: 45)))
        let currentTime = try #require(calendar.date(from: DateComponents(hour: 9, minute: 48)))

        let workedTime = calculator.activeWorkedTime(checkIn: checkIn, currentTime: currentTime)

        #expect(workedTime == 63 * 60)
    }

    @Test func balanceAdjustedLeaveTimeUsesPositiveBalanceToLeaveEarlier() throws {
        let calendar = Calendar(identifier: .gregorian)
        let checkIn = try #require(calendar.date(from: DateComponents(hour: 8, minute: 30)))
        let expectedLeaveTime = try #require(calendar.date(from: DateComponents(hour: 16, minute: 15)))

        let leaveTime = calculator.balanceAdjustedLeaveTime(
            checkIn: checkIn,
            monthlyBalance: 60 * 60
        )

        #expect(leaveTime == expectedLeaveTime)
    }

    @Test func balanceAdjustedLeaveTimeUsesNegativeBalanceToLeaveLater() throws {
        let calendar = Calendar(identifier: .gregorian)
        let checkIn = try #require(calendar.date(from: DateComponents(hour: 8, minute: 30)))
        let expectedLeaveTime = try #require(calendar.date(from: DateComponents(hour: 17, minute: 45)))

        let leaveTime = calculator.balanceAdjustedLeaveTime(
            checkIn: checkIn,
            monthlyBalance: -(30 * 60)
        )

        #expect(leaveTime == expectedLeaveTime)
    }

    @Test func balanceAdjustedLeaveTimeIsHiddenForZeroBalance() throws {
        let checkIn = Date(timeIntervalSinceReferenceDate: 0)

        let leaveTime = calculator.balanceAdjustedLeaveTime(
            checkIn: checkIn,
            monthlyBalance: 0
        )

        #expect(leaveTime == nil)
    }

    @Test func flexibleDayIgnoresCheckInAndHasZeroBalanceAtConfiguredEndTime() throws {
        let calendar = Calendar(identifier: .gregorian)
        let day = try #require(calendar.date(from: DateComponents(year: 2026, month: 10, day: 15)))
        let checkIn = try #require(calendar.date(bySettingHour: 11, minute: 0, second: 0, of: day))
        let checkOut = try #require(calendar.date(bySettingHour: 17, minute: 15, second: 0, of: day))
        let workDay = WorkDay(
            day: day,
            checkIn: checkIn,
            checkOut: checkOut,
            isFlexibleDay: true,
            flexibleDayEndTime: checkOut
        )

        #expect(calculator.workedTime(for: workDay) == WorkBalanceDefaults.standardWorkdayDuration)
        #expect(calculator.dailyBalance(for: workDay) == 0)
    }

    @Test func flexibleDayCountsEarlyDepartureAsNegativeBalance() throws {
        let calendar = Calendar(identifier: .gregorian)
        let day = try #require(calendar.date(from: DateComponents(year: 2026, month: 10, day: 15)))
        let checkIn = try #require(calendar.date(bySettingHour: 11, minute: 0, second: 0, of: day))
        let checkOut = try #require(calendar.date(bySettingHour: 16, minute: 45, second: 0, of: day))
        let expectedEndTime = try #require(calendar.date(bySettingHour: 17, minute: 15, second: 0, of: day))
        let workDay = WorkDay(
            day: day,
            checkIn: checkIn,
            checkOut: checkOut,
            isFlexibleDay: true,
            flexibleDayEndTime: expectedEndTime
        )

        #expect(calculator.dailyBalance(for: workDay) == -(30 * 60))
    }

    @Test func flexibleDayDoesNotAddOvertimeAfterConfiguredEndTime() throws {
        let calendar = Calendar(identifier: .gregorian)
        let day = try #require(calendar.date(from: DateComponents(year: 2026, month: 10, day: 15)))
        let checkIn = try #require(calendar.date(bySettingHour: 11, minute: 0, second: 0, of: day))
        let checkOut = try #require(calendar.date(bySettingHour: 18, minute: 0, second: 0, of: day))
        let expectedEndTime = try #require(calendar.date(bySettingHour: 17, minute: 15, second: 0, of: day))
        let workDay = WorkDay(
            day: day,
            checkIn: checkIn,
            checkOut: checkOut,
            isFlexibleDay: true,
            flexibleDayEndTime: expectedEndTime
        )

        #expect(calculator.dailyBalance(for: workDay) == 0)
    }

}
