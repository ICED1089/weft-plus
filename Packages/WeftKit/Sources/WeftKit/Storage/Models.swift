import Foundation
import SwiftData

public enum ClassificationSource: String, Codable, Sendable {
    /// Matched a built-in rule.
    case builtin
    /// Matched a rule the user created.
    case rule
    /// Classified by the model, on device or remote.
    case ai
    /// Waiting for the model.
    case pending
    /// No model could answer, so `CategoryGuess` picked one; a model replaces it later.
    case guess
    /// The user changed this one segment by hand; never reclassified automatically.
    case manual
}

@Model
public final class ActivitySegment {
    #Index<ActivitySegment>([\.start], [\.classificationKey])

    public var start: Date
    public var end: Date
    public var bundleID: String
    public var appName: String
    public var title: String?
    public var url: String?
    public var domain: String?
    public var browserTabID: String?
    public var browserWindowID: String?
    public var browserProfileID: String?
    public var browserGroupPath: String?
    public var browserSection: String?
    public var categoryKey: String
    public var classificationSourceRaw: String
    public var classificationKey: String

    public init(context: ActivityContext, start: Date, categoryKey: String, source: ClassificationSource) {
        self.start = start
        self.end = start
        self.bundleID = context.bundleID
        self.appName = context.appName
        self.title = context.title
        self.url = context.url
        self.domain = context.domain
        self.browserTabID = context.browserTabID
        self.browserWindowID = context.browserWindowID
        self.browserProfileID = context.browserProfileID
        self.browserGroupPath = context.browserGroupPath
        self.browserSection = context.browserSection
        self.categoryKey = categoryKey
        self.classificationSourceRaw = source.rawValue
        self.classificationKey = context.classificationKey
    }

    public var classificationSource: ClassificationSource {
        get { ClassificationSource(rawValue: classificationSourceRaw) ?? .pending }
        set { classificationSourceRaw = newValue.rawValue }
    }

    public var duration: TimeInterval { end.timeIntervalSince(start) }

    public var context: ActivityContext {
        ActivityContext(bundleID: bundleID, appName: appName, title: title, url: url, domain: domain,
                        browserTabID: browserTabID, browserWindowID: browserWindowID, browserProfileID: browserProfileID,
                        browserGroupPath: browserGroupPath, browserSection: browserSection)
    }
}

public extension PersistentModel {
    /// Sets the property only if the value is new. SwiftData reports every assignment as a
    /// change, and every view showing the model redraws for it.
    func update<Value: Equatable>(_ keyPath: ReferenceWritableKeyPath<Self, Value>, to value: Value) {
        if self[keyPath: keyPath] != value { self[keyPath: keyPath] = value }
    }
}

public extension Sequence<ActivitySegment> {
    /// In time order, reading each start once. Sorting a query by `start` instead compares
    /// through the property on every step, and with a day's worth of segments that costs
    /// more than drawing the day.
    func sortedByStart() -> [ActivitySegment] {
        map { (segment: $0, start: $0.start) }.sorted { $0.start < $1.start }.map(\.segment)
    }
}

@Model
public final class CategoryRecord {
    @Attribute(.unique) public var key: String
    public var name: String
    public var colorHex: String
    public var isFocusTime: Bool
    public var isMeeting: Bool
    public var blockInFocus: Bool
    public var isDoNotTrack: Bool
    public var hint: String
    public var sortOrder: Int

    public init(_ definition: CategoryDefinition, sortOrder: Int) {
        key = definition.key
        name = definition.name
        colorHex = definition.colorHex
        isFocusTime = definition.isFocusTime
        isMeeting = definition.isMeeting
        blockInFocus = definition.blockInFocus
        isDoNotTrack = definition.isDoNotTrack
        hint = definition.hint
        self.sortOrder = sortOrder
    }

    public var definition: CategoryDefinition {
        CategoryDefinition(
            key: key, name: name, colorHex: colorHex, isFocusTime: isFocusTime, isMeeting: isMeeting,
            blockInFocus: blockInFocus, isDoNotTrack: isDoNotTrack, hint: hint
        )
    }
}

@Model
public final class UserRule {
    public var fieldRaw: String
    public var pattern: String
    public var categoryKey: String
    public var createdAt: Date

    public init(field: RuleField, pattern: String, categoryKey: String) {
        fieldRaw = field.rawValue
        self.pattern = pattern
        self.categoryKey = categoryKey
        createdAt = .now
    }

    public var field: RuleField { RuleField(rawValue: fieldRaw) ?? .bundleID }

    public var rule: Rule {
        Rule(field: field, pattern: pattern, categoryKey: categoryKey, source: .user)
    }
}

@Model
public final class AIClassificationRecord {
    @Attribute(.unique) public var key: String
    public var categoryKey: String
    public var confidenceRaw: String
    public var createdAt: Date
    /// The user looked at this answer in Review and kept it, so Review stops listing it.
    public var reviewed: Bool = false

    public init(key: String, categoryKey: String, confidence: AIConfidence) {
        self.key = key
        self.categoryKey = categoryKey
        confidenceRaw = confidence.rawValue
        createdAt = .now
    }

    public var confidence: AIConfidence { AIConfidence(rawValue: confidenceRaw) ?? .low }
}

public enum SessionKind: String, Codable, Sendable, CaseIterable, Identifiable {
    case focus
    case meeting
    case breakTime = "break"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .focus: String(localized: "Focus", bundle: .module)
        case .meeting: String(localized: "Meeting", bundle: .module)
        case .breakTime: String(localized: "Break", bundle: .module)
        }
    }
}

@Model
public final class SessionRecord {
    #Index<SessionRecord>([\.start])

    public var kindRaw: String
    public var start: Date
    public var end: Date
    public var plannedDuration: TimeInterval
    public var focusScore: Int?
    public var focusPercent: Double?
    public var distractions: Int
    public var rating: Int?

    public init(kind: SessionKind, start: Date, end: Date, plannedDuration: TimeInterval) {
        kindRaw = kind.rawValue
        self.start = start
        self.end = end
        self.plannedDuration = plannedDuration
        distractions = 0
    }

    public var kind: SessionKind { SessionKind(rawValue: kindRaw) ?? .focus }
}

/// A generated description of a time entry, keyed by `TimeEntry.key` and the language it is in.
@Model
public final class TimeEntrySummary {
    @Attribute(.unique) public var key: String
    public var text: String
    public var createdAt: Date

    public init(key: String, text: String) {
        self.key = key
        self.text = text
        createdAt = .now
    }
}

/// A coding agent's session: Claude Code, Codex, pi, or one HAPI manages. Only what identifies
/// it is kept; prompts and replies never are.
@Model
public final class AgentSession {
    /// `claude:<session id>`, `codex:<root thread id>`, `pi:<session id>` or `hapi:<session id>`.
    @Attribute(.unique) public var key: String
    public var sourceRaw: String
    /// `claude`, `codex`, `pi`, or whichever agent HAPI reports.
    public var flavor: String
    public var agentSessionID: String
    public var hapiSessionID: String?
    public var title: String?
    public var projectPath: String?
    /// The `Project` its folder belongs to, `Project.none` for a folder that isn't one, or nil
    /// until it's been worked out. Worked out once, while the folder still exists.
    public var projectKey: String?
    /// The machine it ran on; nil for this Mac.
    public var host: String?
    public var lastActivity: Date

    public init(key: String, source: AgentSource, flavor: String, agentSessionID: String, lastActivity: Date) {
        self.key = key
        sourceRaw = source.rawValue
        self.flavor = flavor
        self.agentSessionID = agentSessionID
        self.lastActivity = lastActivity
    }

    public var source: AgentSource { AgentSource(rawValue: sourceRaw) ?? .claudeCode }
}

/// A stretch of time an agent was working: a turn, minus the user's answers and long
/// silences. Separate from `ActivitySegment`, which is only ever the user's own time.
@Model
public final class AgentSpan {
    #Index<AgentSpan>([\.start], [\.end], [\.sessionKey])

    /// `<turn id>#<piece>`.
    @Attribute(.unique) public var key: String
    public var sessionKey: String
    public var turnID: String
    /// The log (or HAPI session) this came from, so it can be replaced when that's read again.
    public var fileKey: String
    public var turnStart: Date
    public var start: Date
    public var end: Date
    /// The last piece of a turn that hasn't ended; while the agent works it runs up to now.
    public var isOpen: Bool
    public var triggerRaw: String
    public var isSubagent: Bool
    /// Time the turn waited for the user; on its first piece only, so sums stay right.
    public var waitedOnUser: TimeInterval

    public init(key: String, sessionKey: String, turnID: String, fileKey: String, turnStart: Date,
                start: Date, end: Date, isOpen: Bool, trigger: AgentTrigger, isSubagent: Bool, waitedOnUser: TimeInterval) {
        self.key = key
        self.sessionKey = sessionKey
        self.turnID = turnID
        self.fileKey = fileKey
        self.turnStart = turnStart
        self.start = start
        self.end = end
        self.isOpen = isOpen
        triggerRaw = trigger.rawValue
        self.isSubagent = isSubagent
        self.waitedOnUser = waitedOnUser
    }

    public var trigger: AgentTrigger { AgentTrigger(rawValue: triggerRaw) ?? .user }
}

/// What agents worked on: a git repository, wherever it's checked out, or else a folder.
/// Agent sessions point at it by `key`.
@Model
public final class Project {
    /// For sessions in temporary folders or the home folder.
    public static let none = "none"

    /// `git:<remote>`, `folder:<path>`, or `folder:<host>:<path>` for another machine.
    @Attribute(.unique) public var key: String
    public var name: String
    /// The repository's main checkout, or the folder; on `host` when that's set.
    public var path: String
    /// `github.com/owner/repo`, never with credentials.
    public var remote: String?
    /// The machine it's on; nil for this Mac.
    public var host: String?
    /// Its color in charts, given once so it stays the same.
    public var colorSlot: Int
    public var createdAt: Date

    public init(_ identity: ProjectIdentity, colorSlot: Int) {
        key = identity.key
        name = identity.name
        path = identity.path
        remote = identity.remote
        host = identity.host
        self.colorSlot = colorSlot
        createdAt = .now
    }
}

public enum WorkTaskPriority: Int, Codable, CaseIterable, Sendable, Identifiable {
    case low = 1
    case medium = 2
    case high = 3
    public var id: Int { rawValue }
}

public enum GoalHorizon: String, Codable, CaseIterable, Sendable, Identifiable {
    case daily, weekly, shortTerm, seasonal, longTerm, yearly
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .daily: String(localized: "Daily")
        case .weekly: String(localized: "Weekly")
        case .shortTerm: String(localized: "Short-term")
        case .seasonal: String(localized: "Seasonal")
        case .longTerm: String(localized: "Long-term")
        case .yearly: String(localized: "Yearly")
        }
    }
}

public enum WorkTimeEntrySource: String, Codable, Sendable {
    case manual
    case suggested
}

/// User-facing project/folder. Kept separate from the agent repository Project model.
@Model
public final class WorkProject {
    #Index<WorkProject>([\.parentID])
    @Attribute(.unique) public var id: String
    public var name: String
    public var parentID: String?
    public var colorHex: String
    public var createdAt: Date
    public var archivedAt: Date?

    public init(id: String = UUID().uuidString, name: String, parentID: String? = nil,
                colorHex: String = "#64748b", createdAt: Date = .now) {
        self.id = id
        self.name = name
        self.parentID = parentID
        self.colorHex = colorHex
        self.createdAt = createdAt
    }

    public var isArchived: Bool { archivedAt != nil }
}

/// A task supports nesting, priority, estimates, due dates and a separate deadline.
@Model
public final class WorkTask {
    #Index<WorkTask>([\.projectID], [\.parentID], [\.completedAt], [\.dueAt], [\.deadlineAt])
    @Attribute(.unique) public var id: String
    public var title: String
    public var projectID: String?
    public var parentID: String?
    public var priorityRaw: Int
    public var estimateSeconds: TimeInterval
    public var dueAt: Date?
    public var deadlineAt: Date?
    public var notes: String
    public var sortOrder: Int
    public var createdAt: Date
    public var completedAt: Date?

    public init(id: String = UUID().uuidString, title: String, projectID: String? = nil,
                parentID: String? = nil, priority: WorkTaskPriority = .medium,
                estimateSeconds: TimeInterval = 0, dueAt: Date? = nil, deadlineAt: Date? = nil,
                notes: String = "", sortOrder: Int = 0, createdAt: Date = .now) {
        self.id = id
        self.title = title
        self.projectID = projectID
        self.parentID = parentID
        priorityRaw = priority.rawValue
        self.estimateSeconds = max(0, estimateSeconds)
        self.dueAt = dueAt
        self.deadlineAt = deadlineAt
        self.notes = notes
        self.sortOrder = sortOrder
        self.createdAt = createdAt
    }

    public var priority: WorkTaskPriority {
        get { WorkTaskPriority(rawValue: priorityRaw) ?? .medium }
        set { priorityRaw = newValue.rawValue }
    }

    public var isCompleted: Bool { completedAt != nil }
}

/// A manual time entry. Automatic activity remains separate until the user approves a suggestion.
@Model
public final class WorkTimeEntry {
    #Index<WorkTimeEntry>([\.start], [\.end])
    @Attribute(.unique) public var id: String
    public var projectID: String?
    public var taskID: String?
    public var start: Date
    public var end: Date?
    public var pausedSeconds: TimeInterval
    public var pausedAt: Date?
    public var sourceRaw: String
    public var note: String

    public init(id: String = UUID().uuidString, projectID: String? = nil, taskID: String? = nil,
                start: Date = .now, source: WorkTimeEntrySource = .manual, note: String = "") {
        self.id = id
        self.projectID = projectID
        self.taskID = taskID
        self.start = start
        self.pausedSeconds = 0
        self.sourceRaw = source.rawValue
        self.note = note
    }

    public var source: WorkTimeEntrySource {
        get { WorkTimeEntrySource(rawValue: sourceRaw) ?? .manual }
        set { sourceRaw = newValue.rawValue }
    }

    public var isOpen: Bool { end == nil }
    public var isPaused: Bool { end == nil && pausedAt != nil }

    public func duration(at date: Date = .now) -> TimeInterval {
        let finish = end ?? date
        let currentPause = pausedAt.map { max(0, finish.timeIntervalSince($0)) } ?? 0
        return max(0, finish.timeIntervalSince(start) - pausedSeconds - currentPause)
    }
}

/// A scheduled work block mirrored to Apple Calendar when the user requests it.
@Model
public final class WorkTimeBlock {
    #Index<WorkTimeBlock>([\.start], [\.taskID])
    @Attribute(.unique) public var id: String
    public var taskID: String?
    public var projectID: String?
    /// Snapshot so the block remains readable if the task is later deleted.
    public var title: String
    public var start: Date
    public var end: Date
    public var calendarEventIdentifier: String?
    public var calendarIdentifier: String?
    public var createdAt: Date

    public init(id: String = UUID().uuidString, taskID: String? = nil, projectID: String? = nil,
                title: String, start: Date, end: Date, calendarEventIdentifier: String? = nil,
                calendarIdentifier: String? = nil, createdAt: Date = .now) {
        self.id = id
        self.taskID = taskID
        self.projectID = projectID
        self.title = title
        self.start = start
        self.end = max(start, end)
        self.calendarEventIdentifier = calendarEventIdentifier
        self.calendarIdentifier = calendarIdentifier
        self.createdAt = createdAt
    }

    public var duration: TimeInterval { max(0, end.timeIntervalSince(start)) }
    public var isInCalendar: Bool { calendarEventIdentifier != nil }
}

/// One Apple Reminders item linked to a local task. Sync is explicitly user-triggered.
@Model
public final class WorkTaskReminderLink {
    @Attribute(.unique) public var taskID: String
    public var reminderIdentifier: String
    public var reminderCalendarIdentifier: String?
    public var lastSyncedAt: Date

    public init(taskID: String, reminderIdentifier: String, reminderCalendarIdentifier: String?,
                lastSyncedAt: Date = .now) {
        self.taskID = taskID
        self.reminderIdentifier = reminderIdentifier
        self.reminderCalendarIdentifier = reminderCalendarIdentifier
        self.lastSyncedAt = lastSyncedAt
    }
}

/// Hierarchical goal. Progress can be manual or rolled up from linked tasks in a later milestone.
@Model
public final class GoalRecord {
    #Index<GoalRecord>([\.parentID], [\.horizonRaw], [\.endAt])
    @Attribute(.unique) public var id: String
    public var title: String
    public var details: String
    public var horizonRaw: String
    public var parentID: String?
    public var projectID: String?
    public var taskID: String?
    public var targetValue: Double
    public var progressValue: Double
    public var unit: String
    public var startAt: Date
    public var endAt: Date?
    public var createdAt: Date
    public var completedAt: Date?

    public init(id: String = UUID().uuidString, title: String, horizon: GoalHorizon,
                details: String = "", parentID: String? = nil, projectID: String? = nil,
                taskID: String? = nil, targetValue: Double = 1, progressValue: Double = 0,
                unit: String = "items", startAt: Date = .now, endAt: Date? = nil) {
        self.id = id
        self.title = title
        self.details = details
        horizonRaw = horizon.rawValue
        self.parentID = parentID
        self.projectID = projectID
        self.taskID = taskID
        self.targetValue = max(0, targetValue)
        self.progressValue = max(0, progressValue)
        self.unit = unit
        self.startAt = startAt
        self.endAt = endAt
        createdAt = .now
    }

    public var horizon: GoalHorizon {
        get { GoalHorizon(rawValue: horizonRaw) ?? .weekly }
        set { horizonRaw = newValue.rawValue }
    }

    public var isCompleted: Bool { completedAt != nil || (targetValue > 0 && progressValue >= targetValue) }
}

/// A finished day of the user's activity, added up (`DayRollup`), so reports over months and
/// years don't read every segment again. `DaySummaries` keeps them up to date.
@Model
public final class DaySummary {
    @Attribute(.unique) public var start: Date
    public var end: Date
    /// What it was added up with (`DaySummaries.inputs`); anything else means do it again.
    public var inputs: String
    /// The `DayRollup`, as JSON.
    public var data: Data

    public init(day: DateInterval, inputs: String, data: Data) {
        start = day.start
        end = day.end
        self.inputs = inputs
        self.data = data
    }
}

/// A local/HAPI identity confirmed by the hub. When the HAPI session has imported history,
/// that history is authoritative, even outside the report's sliding time window.
@Model
public final class HAPISessionLink {
    @Attribute(.unique) public var hapiID: String
    public var localKey: String

    public init(hapiID: String, localKey: String) {
        self.hapiID = hapiID
        self.localKey = localKey
    }
}

/// How far an agent log has been read.
@Model
public final class AgentLogCursor {
    @Attribute(.unique) public var path: String
    public var kindRaw: String
    /// The file's inode; a new one means the file was replaced and is read again from the start.
    public var fileID: Int64
    /// The size when last read; an unchanged size means nothing new.
    public var size: Int64
    /// Always the start of a line: the first turn not finished yet, or the end of the file.
    public var resumeOffset: Int64
    /// Codex says which session a thread belongs to only on its first line.
    public var sessionKey: String?
    /// Nothing in the file counts (an automated review, an old format).
    public var skipped: Bool
    public var scannedAt: Date

    public init(path: String, kind: AgentLogKind) {
        self.path = path
        kindRaw = kind.rawValue
        fileID = 0
        size = 0
        resumeOffset = 0
        skipped = false
        scannedAt = .now
    }
}

public enum WeftSchema {
    public static let models: [any PersistentModel.Type] = [
        ActivitySegment.self, CategoryRecord.self, UserRule.self, AIClassificationRecord.self, SessionRecord.self,
        TimeEntrySummary.self, AgentSession.self, AgentSpan.self, AgentLogCursor.self,
        HAPISessionLink.self, Project.self, DaySummary.self,
        WorkProject.self, WorkTask.self, WorkTimeEntry.self, GoalRecord.self,
        WorkTimeBlock.self, WorkTaskReminderLink.self,
    ]

    public static let folderName = "Weft"
    public static let storeName = "Weft.store"

    public static var dataFolder: URL {
        URL.applicationSupportDirectory.appending(path: folderName, directoryHint: .isDirectory)
    }

    /// Store under `~/Library/Application Support/Weft/`.
    @MainActor
    public static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        let schema = Schema(models)
        let configuration: ModelConfiguration
        if inMemory {
            configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        } else {
            try FileManager.default.createDirectory(at: dataFolder, withIntermediateDirectories: true)
            configuration = ModelConfiguration(schema: schema, url: dataFolder.appending(path: storeName))
        }
        return try ModelContainer(for: schema, configurations: configuration)
    }
}
