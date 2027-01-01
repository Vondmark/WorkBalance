import Foundation
import SwiftData
import Testing
@testable import WorkTimeBalance

@MainActor
struct WorkDayDeletionTests {
    @Test(arguments: ["calendar", "list", "today"])
    func deletesOnlyOpenedDay(source: String) throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: WorkDay.self, configurations: configuration)
        let context = container.mainContext
        let calendar = Calendar(identifier: .gregorian)
        let day = try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: 15, hour: 9)))
        let next = try #require(calendar.date(byAdding: .day, value: 1, to: day))
        let repository = WorkDayRepository(modelContext: context, calendar: calendar)
        let service = WorkDayService(repository: repository, calendar: calendar)
        for date in [day, next] {
            _ = try service.updateWorkDay(for: date, checkIn: date, checkOut: nil)
        }

        if source == "today" {
            var now = day
            let today = TodayViewModel(calendar: calendar, dateProvider: { now })
            today.loadToday(modelContext: context)
            today.beginEditingToday()
            #expect(today.canDeleteToday)
            now = next
            today.deleteToday(modelContext: context)
            #expect(!today.isEditingToday)
            #expect(today.checkIn == next)
        } else {
            let history = HistoryViewModel(calendar: calendar, dateProvider: { next })
            history.loadCurrentMonth(modelContext: context)
            if source == "calendar" {
                history.selectCalendarDay(day)
                history.beginEditingSelectedCalendarDay(modelContext: context)
            } else {
                let row = try #require(history.rows.first { calendar.isDate($0.day, inSameDayAs: day) })
                history.beginEditing(row: row, modelContext: context)
            }
            #expect(history.canDeleteEditedDay)
            #expect(history.deleteEditedDay(modelContext: context))
            #expect(!history.isEditingWorkDay)
            #expect(history.rows.count == 1)
            history.beginEditing(day: day, modelContext: context)
            #expect(!history.canDeleteEditedDay)
            #expect(!history.deleteEditedDay(modelContext: context))
        }

        #expect(try repository.workDay(for: day) == nil)
        #expect(try repository.workDay(for: next) != nil)
    }
}
