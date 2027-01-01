import Foundation
import SwiftData
import Testing
@testable import WorkTimeBalance

@MainActor
struct BulkMissingWorkDaysViewModelTests {
    @Test func loadMissingWorkDaysSkipsWeekendsAndCompleteWorkDays() throws {
        let calendar = Calendar(identifier: .gregorian)
        let today = try makeDate(calendar: calendar, year: 2026, month: 9, day: 24, hour: 12)
        let container = try makeContainer()
        let settingsStore = try makeSettingsStore()
        let repository = WorkDayRepository(modelContext: container.mainContext, calendar: calendar)
        let service = WorkDayService(repository: repository, calendar: calendar)
        let completeDay = try makeDate(calendar: calendar, year: 2026, month: 9, day: 1)
        let partialDay = try makeDate(calendar: calendar, year: 2026, month: 9, day: 2)
        let saturday = try makeDate(calendar: calendar, year: 2026, month: 9, day: 5)

        _ = try service.updateWorkDay(
            for: completeDay,
            checkIn: try makeDate(calendar: calendar, year: 2026, month: 9, day: 1, hour: 8, minute: 30),
            checkOut: try makeDate(calendar: calendar, year: 2026, month: 9, day: 1, hour: 17, minute: 15)
        )
        _ = try service.updateWorkDay(
            for: partialDay,
            checkIn: try makeDate(calendar: calendar, year: 2026, month: 9, day: 2, hour: 8, minute: 30),
            checkOut: nil
        )

        let viewModel = BulkMissingWorkDaysViewModel(
            calendar: calendar,
            dateProvider: { today },
            settingsStore: settingsStore
        )
        viewModel.loadMissingWorkDays(modelContext: container.mainContext)

        #expect(!viewModel.rows.contains { calendar.isDate($0.day, inSameDayAs: completeDay) })
        #expect(viewModel.rows.contains { calendar.isDate($0.day, inSameDayAs: partialDay) })
        #expect(!viewModel.rows.contains { calendar.isDate($0.day, inSameDayAs: saturday) })
        #expect(viewModel.rows.contains { calendar.isDate($0.day, inSameDayAs: today) })
    }

    @Test func saveSelectedRowsStoresOnlySelectedWorkDays() throws {
        let calendar = Calendar(identifier: .gregorian)
        let today = try makeDate(calendar: calendar, year: 2026, month: 9, day: 3, hour: 12)
        let container = try makeContainer()
        let settingsStore = try makeSettingsStore()
        let targetDay = try makeDate(calendar: calendar, year: 2026, month: 9, day: 3)
        let skippedDay = try makeDate(calendar: calendar, year: 2026, month: 9, day: 1)
        let viewModel = BulkMissingWorkDaysViewModel(
            calendar: calendar,
            dateProvider: { today },
            settingsStore: settingsStore
        )
        viewModel.loadMissingWorkDays(modelContext: container.mainContext)
        viewModel.deselectAll()

        let targetIndex = try #require(viewModel.rows.firstIndex { calendar.isDate($0.day, inSameDayAs: targetDay) })
        viewModel.rows[targetIndex].isSelected = true
        viewModel.rows[targetIndex].checkIn = try makeDate(calendar: calendar, year: 2026, month: 9, day: 3, hour: 9)
        viewModel.rows[targetIndex].checkOut = try makeDate(calendar: calendar, year: 2026, month: 9, day: 3, hour: 18)
        let expectedCheckIn = viewModel.rows[targetIndex].checkIn
        let expectedCheckOut = viewModel.rows[targetIndex].checkOut

        #expect(viewModel.saveSelectedRows(modelContext: container.mainContext))

        let repository = WorkDayRepository(modelContext: container.mainContext, calendar: calendar)
        let savedWorkDay = try #require(repository.workDay(for: targetDay))
        #expect(savedWorkDay.checkIn == expectedCheckIn)
        #expect(savedWorkDay.checkOut == expectedCheckOut)
        #expect(try repository.workDay(for: skippedDay) == nil)
    }

    private func makeContainer() throws -> ModelContainer {
        let schema = Schema([WorkDay.self])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [configuration])
    }

    private func makeSettingsStore() throws -> AppSettingsStore {
        let suiteName = "BulkMissingWorkDaysViewModelTests.\(UUID().uuidString)"
        let userDefaults = try #require(UserDefaults(suiteName: suiteName))
        userDefaults.removePersistentDomain(forName: suiteName)
        return AppSettingsStore(userDefaults: userDefaults)
    }

    private func makeDate(
        calendar: Calendar,
        year: Int,
        month: Int,
        day: Int,
        hour: Int = 0,
        minute: Int = 0
    ) throws -> Date {
        let components = DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)
        return try #require(calendar.date(from: components))
    }
}
