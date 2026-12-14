import AppKit
import Foundation
import Observation
import SwiftData

/// One persisted manual stopwatch. It does not run a one-second background ticker; views
/// render elapsed time with TimelineView, and the engine writes only on state transitions.
@MainActor
@Observable
public final class WorkTimerEngine {
    public private(set) var activeEntry: WorkTimeEntry?
    @ObservationIgnored private let modelContext: ModelContext
    @ObservationIgnored private var sleepObserver: NSObjectProtocol?

    public init(modelContext: ModelContext) {
        self.modelContext = modelContext
        restoreActiveEntry()
        sleepObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.willSleepNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.pause() }
        }
    }

    public var isPaused: Bool { activeEntry?.isPaused ?? false }

    public func start(taskID: String? = nil, projectID: String? = nil, at date: Date = .now) {
        guard activeEntry == nil else { return }
        let entry = WorkTimeEntry(projectID: projectID, taskID: taskID, start: date)
        modelContext.insert(entry)
        try? modelContext.save()
        activeEntry = entry
    }

    public func pause(at date: Date = .now) {
        guard let entry = activeEntry, entry.end == nil, entry.pausedAt == nil else { return }
        entry.pausedAt = date
        try? modelContext.save()
    }

    public func resume(at date: Date = .now) {
        guard let entry = activeEntry, entry.end == nil, let pausedAt = entry.pausedAt else { return }
        entry.pausedSeconds += max(0, date.timeIntervalSince(pausedAt))
        entry.pausedAt = nil
        try? modelContext.save()
    }

    @discardableResult
    public func stop(at date: Date = .now) -> WorkTimeEntry? {
        guard let entry = activeEntry, entry.end == nil else { return nil }
        if let pausedAt = entry.pausedAt {
            entry.pausedSeconds += max(0, date.timeIntervalSince(pausedAt))
            entry.pausedAt = nil
        }
        entry.end = max(entry.start, date)
        try? modelContext.save()
        activeEntry = nil
        return entry
    }

    public func elapsed(at date: Date = .now) -> TimeInterval {
        activeEntry?.duration(at: date) ?? 0
    }

    private func restoreActiveEntry() {
        let descriptor = FetchDescriptor<WorkTimeEntry>(
            predicate: #Predicate { $0.end == nil },
            sortBy: [SortDescriptor(\.start, order: .reverse)]
        )
        let open = (try? modelContext.fetch(descriptor)) ?? []
        guard let newest = open.first else { return }

        // Recover safely after a quit or crash. Pause at launch so time while the app was
        // closed is not silently counted as work.
        if newest.pausedAt == nil { newest.pausedAt = .now }
        for stale in open.dropFirst() {
            stale.end = stale.pausedAt ?? stale.start
            stale.pausedAt = nil
        }
        try? modelContext.save()
        activeEntry = newest
    }
}
