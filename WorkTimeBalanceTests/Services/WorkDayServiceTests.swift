import Foundation
import SwiftData
import Testing
@testable import WorkTimeBalance

@MainActor
struct WorkDayServiceTests {
    @Test func checkOutDoesNotCreateWorkDayWithoutCheckIn() throws {
        let calendar = Calendar(identifier: .gregorian)
        let container = try makeContainer()
        let repository = WorkDayRepository(modelContext: container.mainContext, calendar: calendar)
        let service = WorkDayService(repository: repository, calendar: calendar)
        let date = try #require(calendar.date(from: DateComponents(year: 2026, month: 7, day: 5, hour: 17)))

        let workDay = try service.checkOut(at: date, for: date)

        #expect(workDay == nil)
        #expect(try repository.workDay(for: date) == nil)
    }

    @Test func checkOutStoresLatestTimeAfterCheckIn() throws {
        let calendar = Calendar(identifier: .gregorian)
        let container = try makeContainer()
        let repository = WorkDayRepository(modelContext: container.mainContext, calendar: calendar)
        let service = WorkDayService(repository: repository, calendar: calendar)
        let checkIn = try #require(calendar.date(from: DateComponents(year: 2026, month: 7, day: 5, hour: 8, minute: 30)))
        let checkOut = try #require(calendar.date(from: DateComponents(year: 2026, month: 7, day: 5, hour: 17, minute: 15)))

        _ = try service.checkIn(at: checkIn, for: checkIn)
        let workDay = try #require(service.checkOut(at: checkOut, for: checkOut))

        #expect(workDay.checkIn == checkIn)
        #expect(workDay.checkOut == checkOut)
    }

    private func makeContainer() throws -> ModelContainer {
        let schema = Schema([WorkDay.self])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [configuration])
    }
}
