import EventKit
import Foundation
import Observation
import SwiftData

enum ApplePlannerAccess: String {
    case notRequested
    case fullAccess
    case writeOnly
    case denied
    case restricted
    case unknown

    var title: String {
        switch self {
        case .notRequested: "Not connected"
        case .fullAccess: "Full access"
        case .writeOnly: "Write-only access"
        case .denied: "Access denied"
        case .restricted: "Restricted by macOS"
        case .unknown: "Unknown"
        }
    }
}

@MainActor
@Observable
final class ApplePlanner {
    private enum PlannerError: LocalizedError {
        case remindersAccessRequired
        case calendarAccessRequired
        case noRemindersList
        case noDefaultCalendar
        case taskNotFound
        case invalidTimeRange

        var errorDescription: String? {
            switch self {
            case .remindersAccessRequired:
                "Weft needs Reminders access. Allow it in System Settings → Privacy & Security → Reminders."
            case .calendarAccessRequired:
                "Weft needs permission to create Calendar events. Allow it in System Settings → Privacy & Security → Calendars."
            case .noRemindersList:
                "No default Reminders list is available. Create a list in Apple Reminders and try again."
            case .noDefaultCalendar:
                "No default Calendar is available. Set a default calendar in Apple Calendar and try again."
            case .taskNotFound:
                "This task no longer exists."
            case .invalidTimeRange:
                "The calendar block must end after it starts."
            }
        }
    }

    private let store = EKEventStore()
    private let modelContext: ModelContext

    private(set) var remindersAccess: ApplePlannerAccess = .notRequested
    private(set) var calendarAccess: ApplePlannerAccess = .notRequested
    private(set) var isWorking = false
    var lastError: String?
    var lastMessage: String?

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
        refreshAccess()
    }

    func refreshAccess() {
        remindersAccess = Self.access(EKEventStore.authorizationStatus(for: .reminder))
        calendarAccess = Self.access(EKEventStore.authorizationStatus(for: .event))
    }

    func connectReminders() async {
        guard !isWorking else { return }
        isWorking = true
        lastMessage = nil
        lastError = nil
        defer { isWorking = false }
        do {
            let granted = try await store.requestFullAccessToReminders()
            refreshAccess()
            guard granted else { throw PlannerError.remindersAccessRequired }
            lastError = nil
            lastMessage = "Apple Reminders is connected."
        } catch {
            refreshAccess()
            lastError = error.localizedDescription
        }
    }

    func connectCalendar() async {
        guard !isWorking else { return }
        isWorking = true
        lastMessage = nil
        lastError = nil
        defer { isWorking = false }
        do {
            let granted = try await store.requestWriteOnlyAccessToEvents()
            refreshAccess()
            guard granted else { throw PlannerError.calendarAccessRequired }
            lastError = nil
            lastMessage = "Calendar can now receive scheduled work blocks. Weft cannot read your calendar events."
        } catch {
            refreshAccess()
            lastError = error.localizedDescription
        }
    }

    /// Pushes one task to Apple Reminders. Pressing the button again updates the same item.
    /// It reads reminders only to locate a prior export by its Weft URL; it does not import
    /// reminder changes into local task fields.
    func syncReminder(for taskID: String) async {
        guard !isWorking else { return }
        isWorking = true
        lastMessage = nil
        lastError = nil
        defer { isWorking = false }

        do {
            try await requireRemindersAccess()
            let task = try task(withID: taskID)
            let link = try reminderLink(forTaskID: taskID)
            let existing = await existingReminder(forTaskID: taskID, link: link)
            let reminder = existing ?? EKReminder(eventStore: store)

            let linkedCalendar: EKCalendar?
            if let identifier = link?.reminderCalendarIdentifier {
                linkedCalendar = store.calendar(withIdentifier: identifier)
            } else {
                linkedCalendar = nil
            }
            guard let calendar = existing?.calendar ?? linkedCalendar ?? store.defaultCalendarForNewReminders() else {
                throw PlannerError.noRemindersList
            }

            reminder.title = task.title
            reminder.notes = task.notes.isEmpty ? "Created by Weft." : task.notes
            reminder.url = URL(string: "weft://task?id=\(task.id)")
            reminder.calendar = calendar
            reminder.priority = reminderPriority(for: task.priority)

            if let dueAt = task.dueAt {
                var reminderCalendar = Calendar(identifier: .gregorian)
                reminderCalendar.timeZone = .current
                var dueComponents = reminderCalendar.dateComponents([.year, .month, .day], from: dueAt)
                dueComponents.calendar = reminderCalendar
                dueComponents.timeZone = reminderCalendar.timeZone
                reminder.dueDateComponents = dueComponents
            } else {
                reminder.dueDateComponents = nil
            }

            reminder.isCompleted = task.isCompleted
            reminder.completionDate = task.completedAt
            try store.save(reminder, commit: true)

            if let link {
                link.reminderIdentifier = reminder.calendarItemIdentifier
                link.reminderCalendarIdentifier = calendar.calendarIdentifier
                link.lastSyncedAt = .now
            } else {
                modelContext.insert(WorkTaskReminderLink(
                    taskID: task.id,
                    reminderIdentifier: reminder.calendarItemIdentifier,
                    reminderCalendarIdentifier: calendar.calendarIdentifier
                ))
            }
            try modelContext.save()
            lastError = nil
            lastMessage = "Updated “\(task.title)” in Apple Reminders."
            refreshAccess()
        } catch {
            lastError = error.localizedDescription
        }
    }

    /// Creates a Calendar event and a local plan record. Calendar access is write-only.
    func schedule(taskID: String, start: Date, end: Date) async {
        guard !isWorking else { return }
        isWorking = true
        lastMessage = nil
        lastError = nil
        defer { isWorking = false }

        do {
            guard end > start else { throw PlannerError.invalidTimeRange }
            try await requireCalendarAccess()
            let task = try task(withID: taskID)
            guard let calendar = store.defaultCalendarForNewEvents else {
                throw PlannerError.noDefaultCalendar
            }

            let event = EKEvent(eventStore: store)
            event.title = task.title
            event.startDate = start
            event.endDate = end
            event.calendar = calendar
            event.notes = task.notes.isEmpty ? "Scheduled with Weft." : task.notes
            event.url = URL(string: "weft://task?id=\(task.id)")
            try store.save(event, span: .thisEvent, commit: true)

            let block = WorkTimeBlock(
                taskID: task.id,
                projectID: task.projectID,
                title: task.title,
                start: start,
                end: end,
                calendarEventIdentifier: event.eventIdentifier,
                calendarIdentifier: calendar.calendarIdentifier
            )
            modelContext.insert(block)
            try modelContext.save()
            lastError = nil
            lastMessage = "Added “\(task.title)” to Apple Calendar."
            refreshAccess()
        } catch {
            lastError = error.localizedDescription
        }
    }

    private func requireRemindersAccess() async throws {
        switch EKEventStore.authorizationStatus(for: .reminder) {
        case .fullAccess:
            return
        case .notDetermined:
            guard try await store.requestFullAccessToReminders() else {
                throw PlannerError.remindersAccessRequired
            }
        case .denied, .restricted, .writeOnly:
            throw PlannerError.remindersAccessRequired
        @unknown default:
            throw PlannerError.remindersAccessRequired
        }
        refreshAccess()
    }

    private func requireCalendarAccess() async throws {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess, .writeOnly:
            return
        case .notDetermined:
            guard try await store.requestWriteOnlyAccessToEvents() else {
                throw PlannerError.calendarAccessRequired
            }
        case .denied, .restricted:
            throw PlannerError.calendarAccessRequired
        @unknown default:
            throw PlannerError.calendarAccessRequired
        }
        refreshAccess()
    }

    /// EventKit's local calendarItemIdentifier can change after a full calendar sync.
    /// The stable Weft URL is a fallback so a later export can still find the same reminder.
    private func existingReminder(forTaskID taskID: String, link: WorkTaskReminderLink?) async -> EKReminder? {
        if let identifier = link?.reminderIdentifier,
           let reminder = store.calendarItem(withIdentifier: identifier) as? EKReminder {
            return reminder
        }

        guard let targetURL = URL(string: "weft://task?id=\(taskID)")?.absoluteString else { return nil }
        let predicate = store.predicateForReminders(in: nil)
        let identifier: String? = await withCheckedContinuation { (continuation: CheckedContinuation<String?, Never>) in
            store.fetchReminders(matching: predicate) { reminders in
                let match = reminders?.first(where: { $0.url?.absoluteString == targetURL })
                continuation.resume(returning: match?.calendarItemIdentifier)
            }
        }
        return identifier.flatMap { store.calendarItem(withIdentifier: $0) as? EKReminder }
    }

    private func task(withID id: String) throws -> WorkTask {
        let taskID = id
        let descriptor = FetchDescriptor<WorkTask>(predicate: #Predicate { $0.id == taskID })
        guard let task = try modelContext.fetch(descriptor).first else { throw PlannerError.taskNotFound }
        return task
    }

    private func reminderLink(forTaskID id: String) throws -> WorkTaskReminderLink? {
        let taskID = id
        let descriptor = FetchDescriptor<WorkTaskReminderLink>(predicate: #Predicate { $0.taskID == taskID })
        return try modelContext.fetch(descriptor).first
    }

    private func reminderPriority(for priority: WorkTaskPriority) -> Int {
        switch priority {
        case .high: 4
        case .medium: 5
        case .low: 6
        }
    }

    private static func access(_ status: EKAuthorizationStatus) -> ApplePlannerAccess {
        switch status {
        case .notDetermined: .notRequested
        case .fullAccess: .fullAccess
        case .writeOnly: .writeOnly
        case .denied: .denied
        case .restricted: .restricted
        @unknown default: .unknown
        }
    }
}
