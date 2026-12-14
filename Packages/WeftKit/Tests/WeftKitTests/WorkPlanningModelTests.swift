import Foundation
import Testing
import SwiftData
@testable import WeftKit

@MainActor
struct WorkPlanningModelTests {
    @Test func scheduledBlockKeepsItsTimeRangeAndExternalLink() throws {
        let container = try WeftSchema.makeContainer(inMemory: true)
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let block = WorkTimeBlock(
            taskID: "task-1",
            projectID: "project-1",
            title: "Prepare proposal",
            start: start,
            end: start.addingTimeInterval(90 * 60),
            calendarEventIdentifier: "calendar-event-1",
            calendarIdentifier: "calendar-1"
        )

        container.mainContext.insert(block)
        try container.mainContext.save()

        let stored = try #require(container.mainContext.fetch(FetchDescriptor<WorkTimeBlock>()).first)
        #expect(stored.duration == 90 * 60)
        #expect(stored.isInCalendar)
        #expect(stored.taskID == "task-1")
        #expect(stored.calendarEventIdentifier == "calendar-event-1")
    }

    @Test func scheduledBlockNeverHasNegativeDuration() {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let block = WorkTimeBlock(title: "Invalid range", start: date, end: date.addingTimeInterval(-30))
        #expect(block.duration == 0)
        #expect(block.end == date)
    }

    @Test func reminderLinkStoresOneLocalTaskToExternalReminderMapping() throws {
        let container = try WeftSchema.makeContainer(inMemory: true)
        let link = WorkTaskReminderLink(
            taskID: "task-42",
            reminderIdentifier: "reminder-123",
            reminderCalendarIdentifier: "list-abc"
        )
        container.mainContext.insert(link)
        try container.mainContext.save()

        let taskID = "task-42"
        let descriptor = FetchDescriptor<WorkTaskReminderLink>(predicate: #Predicate { $0.taskID == taskID })
        let stored = try #require(container.mainContext.fetch(descriptor).first)
        #expect(stored.reminderIdentifier == "reminder-123")
        #expect(stored.reminderCalendarIdentifier == "list-abc")
    }
}
