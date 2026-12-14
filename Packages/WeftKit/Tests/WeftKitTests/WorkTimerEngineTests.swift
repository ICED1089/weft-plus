import Foundation
import SwiftData
import Testing
@testable import WeftKit

@MainActor
struct WorkTimerEngineTests {
    @Test func stopwatchPausesResumesAndSavesElapsedTime() throws {
        let container = try WeftSchema.makeContainer(inMemory: true)
        let engine = WorkTimerEngine(modelContext: container.mainContext)
        let start = Date(timeIntervalSince1970: 1_700_000_000)

        engine.start(taskID: "task-1", projectID: "project-1", at: start)
        #expect(engine.elapsed(at: start.addingTimeInterval(120)) == 120)

        engine.pause(at: start.addingTimeInterval(120))
        #expect(engine.isPaused)
        #expect(engine.elapsed(at: start.addingTimeInterval(300)) == 120)

        engine.resume(at: start.addingTimeInterval(360))
        #expect(!engine.isPaused)
        #expect(engine.elapsed(at: start.addingTimeInterval(420)) == 180)

        let entry = try #require(engine.stop(at: start.addingTimeInterval(480)))
        #expect(engine.activeEntry == nil)
        #expect(entry.duration(at: start.addingTimeInterval(480)) == 240)
        #expect(entry.end == start.addingTimeInterval(480))
        #expect(entry.taskID == "task-1")
        #expect(entry.projectID == "project-1")
    }

    @Test func restartingPausesAnUnfinishedStopwatchInsteadOfCountingDowntime() throws {
        let container = try WeftSchema.makeContainer(inMemory: true)
        let first = WorkTimerEngine(modelContext: container.mainContext)
        first.start(taskID: "task-1", at: .now)
        let beforeRestart = try #require(first.activeEntry)
        let second = WorkTimerEngine(modelContext: container.mainContext)
        #expect(second.activeEntry?.id == beforeRestart.id)
        #expect(second.isPaused)
    }
}
