import SwiftData
import SwiftUI
import WeftKit

struct WorkView: View {
    @Environment(AppModel.self) private var model
    @Query(sort: \WorkProject.createdAt, order: .forward) private var projects: [WorkProject]
    @Query(sort: \WorkTask.createdAt, order: .reverse) private var tasks: [WorkTask]
    @Query private var entries: [WorkTimeEntry]
    @Query(sort: \GoalRecord.createdAt, order: .reverse) private var goals: [GoalRecord]
    @Query(sort: \WorkTimeBlock.start, order: .forward) private var workBlocks: [WorkTimeBlock]
    @Query private var reminderLinks: [WorkTaskReminderLink]

    init() {
        let since = Calendar.current.date(byAdding: .day, value: -30, to: .now) ?? .now
        _entries = Query(filter: #Predicate<WorkTimeEntry> { $0.start >= since },
                         sort: [SortDescriptor(\.start, order: .reverse)])
    }

    @State private var selectedProjectID: String?
    @State private var selectedTaskID: String?
    @State private var newProjectName = ""
    @State private var selectedParentProjectID: String?
    @State private var newTaskTitle = ""
    @State private var selectedParentTaskID: String?
    @State private var newTaskPriority: WorkTaskPriority = .medium
    @State private var newTaskEstimateMinutes = 0.0
    @State private var hasNewTaskDue = false
    @State private var newTaskDueAt = Date()
    @State private var hasNewTaskDeadline = false
    @State private var newTaskDeadlineAt = Date()
    @State private var showTaskDetails = false
    @State private var schedulingTaskID: String?
    @State private var showScheduleSheet = false
    @State private var newGoalTitle = ""
    @State private var newGoalHorizon: GoalHorizon = .weekly
    @State private var selectedParentGoalID: String?
    @State private var newGoalTarget = 1.0
    @State private var newGoalUnit = "tasks"

    private var openTasks: [WorkTask] {
        tasks.filter { !$0.isCompleted && (selectedProjectID == nil || $0.projectID == selectedProjectID) }
    }

    private var activeLabel: String {
        guard let entry = model.workTimer.activeEntry else { return "No task selected" }
        if let taskID = entry.taskID, let task = tasks.first(where: { $0.id == taskID }) { return task.title }
        if let projectID = entry.projectID, let project = projects.first(where: { $0.id == projectID }) { return project.name }
        return "Unassigned work"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Work").font(.largeTitle.weight(.semibold))
                    Text("Projects, tasks and manual time entries. Automatic activity remains separate until you approve a time-entry suggestion.")
                        .font(.callout).foregroundStyle(.secondary)
                }

                timerCard
                if model.applePlanner.isWorking {
                    ProgressView("Saving to Apple Calendar or Reminders…")
                        .font(.caption)
                }
                if let message = model.applePlanner.lastMessage {
                    Text(message).font(.callout).foregroundStyle(.secondary)
                }
                if let error = model.applePlanner.lastError {
                    Text(error).font(.callout).foregroundStyle(.red)
                }
                goalsSection
                projectAndTaskCreation
                taskList
                scheduledBlocks
                recentTimeEntries
            }
            .padding(24)
            .frame(maxWidth: 900, alignment: .leading)
        }
        .sheet(isPresented: $showScheduleSheet, onDismiss: { schedulingTaskID = nil }) {
            if let taskID = schedulingTaskID, let task = tasks.first(where: { $0.id == taskID }) {
                ScheduleWorkBlockSheet(taskTitle: task.title) { start, end in
                    Task { await model.applePlanner.schedule(taskID: taskID, start: start, end: end) }
                }
                .frame(minWidth: 420, minHeight: 300)
            }
        }
        .onChange(of: model.requestedWorkTaskID) { _, taskID in
            guard let taskID else { return }
            if let task = tasks.first(where: { $0.id == taskID }) {
                selectedProjectID = task.projectID
                selectedTaskID = task.id
            }
            model.requestedWorkTaskID = nil
        }
    }

    private var timerCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 14) {
                Text(activeLabel).font(.headline)
                if model.workTimer.activeEntry != nil && !model.workTimer.isPaused {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        Text(Format.duration(model.workTimer.elapsed(at: context.date)))
                            .font(.system(size: 42, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                    }
                } else {
                    Text(Format.duration(model.workTimer.elapsed()))
                        .font(.system(size: 42, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                }

                HStack {
                    Picker("Project", selection: $selectedProjectID) {
                        Text("No project").tag(String?.none)
                        ForEach(projects.filter { !$0.isArchived }, id: \.id) { project in
                            Text(project.name).tag(Optional(project.id))
                        }
                    }
                    .frame(maxWidth: 240)
                    .disabled(model.workTimer.activeEntry != nil)

                    Picker("Task", selection: $selectedTaskID) {
                        Text("No task").tag(String?.none)
                        ForEach(openTasks, id: \.id) { task in
                            Text(task.title).tag(Optional(task.id))
                        }
                    }
                    .frame(maxWidth: 280)
                    .disabled(model.workTimer.activeEntry != nil)
                }

                HStack {
                    if model.workTimer.activeEntry == nil {
                        Button {
                            model.workTimer.start(taskID: selectedTaskID, projectID: selectedProjectID)
                        } label: {
                            Label("Start stopwatch", systemImage: "play.fill")
                        }
                        .buttonStyle(.borderedProminent)
                    } else {
                        if model.workTimer.isPaused {
                            Button {
                                model.workTimer.resume()
                            } label: {
                                Label("Resume", systemImage: "play.fill")
                            }
                            .buttonStyle(.borderedProminent)
                        } else {
                            Button {
                                model.workTimer.pause()
                            } label: {
                                Label("Pause", systemImage: "pause.fill")
                            }
                            .buttonStyle(.bordered)
                        }
                        Button(role: .destructive) {
                            _ = model.workTimer.stop()
                        } label: {
                            Label("Stop and save", systemImage: "stop.fill")
                        }
                        .buttonStyle(.bordered)
                    }
                    Spacer()
                    if model.workTimer.activeEntry != nil {
                        Text(model.workTimer.isPaused ? "Paused" : "Recording time")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .padding(4)
        } label: {
            Label("Stopwatch", systemImage: "stopwatch")
        }
    }

    private var goalsSection: some View {
        GroupBox("Goals") {
            VStack(alignment: .leading, spacing: 10) {
                TextField("Goal title", text: $newGoalTitle)
                    .textFieldStyle(.roundedBorder)
                HStack {
                    Picker("Horizon", selection: $newGoalHorizon) {
                        ForEach(GoalHorizon.allCases) { horizon in
                            Text(horizon.title).tag(horizon)
                        }
                    }
                    .frame(maxWidth: 180)
                    Picker("Parent goal", selection: $selectedParentGoalID) {
                        Text("Top-level goal").tag(String?.none)
                        ForEach(goals, id: \.id) { goal in
                            Text(goal.title).tag(Optional(goal.id))
                        }
                    }
                    .frame(maxWidth: 220)
                }
                HStack {
                    Stepper("Target: \(Int(newGoalTarget))", value: $newGoalTarget, in: 1...1000, step: 1)
                    TextField("Unit", text: $newGoalUnit).frame(maxWidth: 120)
                    Button("Add goal", action: addGoal)
                        .disabled(newGoalTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                  || newGoalUnit.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                if goals.isEmpty {
                    Text("Create daily, weekly, short-term, seasonal, long-term or yearly goals. Goals can be nested.")
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    ForEach(goals, id: \.id) { goal in
                        HStack(spacing: 8) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(String(repeating: "  ", count: goalDepth(goal)) + goal.title)
                                Text("\(goal.horizon.title) · \(Int(goal.progressValue))/\(Int(goal.targetValue)) \(goal.unit)")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if !goal.isCompleted {
                                Button("+1") {
                                    goal.progressValue = min(goal.targetValue, goal.progressValue + 1)
                                    if goal.isCompleted { goal.completedAt = .now }
                                    try? model.container.mainContext.save()
                                }
                                .buttonStyle(.borderless)
                            } else {
                                Label("Complete", systemImage: "checkmark.circle.fill")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .padding(4)
        }
    }

    private func addGoal() {
        let title = newGoalTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let unit = newGoalUnit.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, !unit.isEmpty else { return }
        let goal = GoalRecord(title: title, horizon: newGoalHorizon, parentID: selectedParentGoalID,
                              targetValue: newGoalTarget, unit: unit)
        model.container.mainContext.insert(goal)
        try? model.container.mainContext.save()
        selectedParentGoalID = nil
        newGoalTitle = ""
    }

    private func goalDepth(_ goal: GoalRecord) -> Int {
        var depth = 0
        var parentID = goal.parentID
        var visited = Set<String>()
        while let id = parentID, depth < 8, visited.insert(id).inserted,
              let parent = goals.first(where: { $0.id == id }) {
            depth += 1
            parentID = parent.parentID
        }
        return depth
    }

    private func projectDepth(_ project: WorkProject) -> Int {
        var depth = 0
        var parentID = project.parentID
        var visited = Set<String>()
        while let id = parentID, depth < 8, visited.insert(id).inserted,
              let parent = projects.first(where: { $0.id == id }) {
            depth += 1
            parentID = parent.parentID
        }
        return depth
    }

    private var projectAndTaskCreation: some View {
        HStack(alignment: .top, spacing: 16) {
            GroupBox("Projects") {
                VStack(alignment: .leading, spacing: 8) {
                    TextField("Project name", text: $newProjectName)
                        .textFieldStyle(.roundedBorder)
                    Picker("Parent folder", selection: $selectedParentProjectID) {
                        Text("Top-level project").tag(String?.none)
                        ForEach(projects.filter { !$0.isArchived }, id: \.id) { project in
                            Text(project.name).tag(Optional(project.id))
                        }
                    }
                    Button("Add project", action: addProject)
                        .disabled(newProjectName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    ForEach(projects.filter { !$0.isArchived }, id: \.id) { project in
                        Button {
                            selectedProjectID = project.id
                            selectedTaskID = nil
                        } label: {
                            HStack {
                                Text(String(repeating: "  ", count: projectDepth(project)) + project.name)
                                Spacer()
                                if selectedProjectID == project.id { Image(systemName: "checkmark") }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(4)
                .frame(minWidth: 220, alignment: .leading)
            }

            GroupBox("Tasks") {
                VStack(alignment: .leading, spacing: 8) {
                    TextField("Task title", text: $newTaskTitle)
                        .textFieldStyle(.roundedBorder)
                    Button("Add task", action: addTask)
                        .disabled(newTaskTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    DisclosureGroup("Task details", isExpanded: $showTaskDetails) {
                        Picker("Parent task", selection: $selectedParentTaskID) {
                            Text("Top-level task").tag(String?.none)
                            ForEach(openTasks, id: \.id) { task in
                                Text(task.title).tag(Optional(task.id))
                            }
                        }
                        Picker("Priority", selection: $newTaskPriority) {
                            ForEach(WorkTaskPriority.allCases) { priority in
                                Text(priority.title).tag(priority)
                            }
                        }
                        Stepper("Estimate: \(Int(newTaskEstimateMinutes)) min", value: $newTaskEstimateMinutes, in: 0...1440, step: 15)
                        Toggle("Set due date", isOn: $hasNewTaskDue)
                        if hasNewTaskDue {
                            DatePicker("Due", selection: $newTaskDueAt, displayedComponents: .date)
                        }
                        Toggle("Set deadline", isOn: $hasNewTaskDeadline)
                        if hasNewTaskDeadline {
                            DatePicker("Deadline", selection: $newTaskDeadlineAt, displayedComponents: .date)
                        }
                    }
                    .font(.caption)
                }
                .padding(4)
                .frame(minWidth: 260, alignment: .leading)
            }
        }
    }

    private var taskList: some View {
        GroupBox("Open tasks") {
            if openTasks.isEmpty {
                ContentUnavailableView("No open tasks", systemImage: "checklist",
                                       description: Text("Create a task above or choose another project."))
                    .frame(maxWidth: .infinity, minHeight: 100)
            } else {
                VStack(spacing: 0) {
                    ForEach(openTasks, id: \.id) { task in
                        HStack(spacing: 10) {
                            Button {
                                selectedTaskID = task.id
                                selectedProjectID = task.projectID
                            } label: {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(task.title).foregroundStyle(.primary)
                                    Text(projectName(task.projectID))
                                        .font(.caption).foregroundStyle(.secondary)
                                    if let due = task.dueAt {
                                        Text("Due \(due.formatted(date: .abbreviated, time: .omitted))")
                                            .font(.caption2).foregroundStyle(.secondary)
                                    }
                                    if let deadline = task.deadlineAt {
                                        Text("Deadline \(deadline.formatted(date: .abbreviated, time: .omitted))")
                                            .font(.caption2).foregroundStyle(.secondary)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                            Spacer()
                            Text(task.priority.title)
                                .font(.caption).foregroundStyle(.secondary)
                            if task.estimateSeconds > 0 {
                                Text("Estimate: \(Format.duration(task.estimateSeconds))")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            if reminderLinks.contains(where: { $0.taskID == task.id }) {
                                Label("Reminders linked", systemImage: "checkmark.circle.fill")
                                    .font(.caption2).foregroundStyle(.secondary)
                            }
                            Menu {
                                Button("Add / Update in Apple Reminders") {
                                    Task { await model.applePlanner.syncReminder(for: task.id) }
                                }
                                Button("Schedule in Apple Calendar…") {
                                    schedulingTaskID = task.id
                                    showScheduleSheet = true
                                }
                            } label: {
                                Image(systemName: "ellipsis.circle")
                            }
                            .menuStyle(.borderlessButton)
                            Button("Complete") {
                                task.completedAt = .now
                                try? model.container.mainContext.save()
                                if reminderLinks.contains(where: { $0.taskID == task.id }) {
                                    Task { await model.applePlanner.syncReminder(for: task.id) }
                                }
                                if selectedTaskID == task.id { selectedTaskID = nil }
                            }
                            .buttonStyle(.borderless)
                        }
                        .padding(.vertical, 8)
                        if task.id != openTasks.last?.id { Divider() }
                    }
                }
                .padding(.horizontal, 4)
            }
        }
    }

    private var scheduledBlocks: some View {
        GroupBox("Scheduled work") {
            let upcoming = workBlocks.filter { $0.end >= Calendar.current.startOfDay(for: .now) }.prefix(10)
            if upcoming.isEmpty {
                Text("Schedule a task to add a work block to Apple Calendar.")
                    .font(.callout).foregroundStyle(.secondary)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(upcoming), id: \.id) { block in
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(block.title)
                                Text("\(block.start.formatted(date: .abbreviated, time: .shortened)) – \(block.end.formatted(date: .omitted, time: .shortened))")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(Format.duration(block.duration))
                                .font(.caption).monospacedDigit().foregroundStyle(.secondary)
                            if block.isInCalendar {
                                Image(systemName: "calendar.badge.checkmark")
                                    .foregroundStyle(.secondary)
                                    .help("Event created in Apple Calendar")
                            } else {
                                Image(systemName: "calendar.badge.exclamationmark")
                                    .foregroundStyle(.orange)
                                    .help("Saved locally; not linked to Apple Calendar")
                            }
                        }
                        .padding(.vertical, 7)
                        Divider()
                    }
                }
            }
        }
    }

    private var recentTimeEntries: some View {
        GroupBox("Recent manual time entries") {
            let completed = entries.filter { $0.end != nil }.prefix(12)
            if completed.isEmpty {
                Text("Stopped stopwatch sessions will appear here.")
                    .font(.callout).foregroundStyle(.secondary)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(completed), id: \.id) { entry in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.taskID.flatMap(taskName) ?? entry.projectID.map { projectName($0) } ?? "Unassigned work")
                                Text(entry.start.formatted(date: .abbreviated, time: .shortened))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(Format.duration(entry.duration()))
                                .monospacedDigit().foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 7)
                        Divider()
                    }
                }
            }
        }
    }

    private func addProject() {
        let name = newProjectName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        let project = WorkProject(name: name, parentID: selectedParentProjectID)
        model.container.mainContext.insert(project)
        try? model.container.mainContext.save()
        selectedProjectID = project.id
        selectedParentProjectID = nil
        newProjectName = ""
    }

    private func addTask() {
        let title = newTaskTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        let inheritedProjectID = selectedParentTaskID.flatMap { parentID in
            tasks.first(where: { $0.id == parentID })?.projectID
        }
        let task = WorkTask(
            title: title, projectID: selectedProjectID ?? inheritedProjectID, parentID: selectedParentTaskID,
            priority: newTaskPriority, estimateSeconds: newTaskEstimateMinutes * 60,
            dueAt: hasNewTaskDue ? newTaskDueAt : nil,
            deadlineAt: hasNewTaskDeadline ? newTaskDeadlineAt : nil
        )
        model.container.mainContext.insert(task)
        try? model.container.mainContext.save()
        selectedTaskID = task.id
        selectedParentTaskID = nil
        newTaskTitle = ""
        newTaskPriority = .medium
        newTaskEstimateMinutes = 0
        hasNewTaskDue = false
        hasNewTaskDeadline = false
        showTaskDetails = false
    }

    private func projectName(_ id: String?) -> String {
        guard let id, let project = projects.first(where: { $0.id == id }) else { return "No project" }
        return project.name
    }

    private func taskName(_ id: String) -> String? {
        tasks.first(where: { $0.id == id })?.title
    }
}

private extension WorkTaskPriority {
    var title: String {
        switch self {
        case .low: "Low"
        case .medium: "Medium"
        case .high: "High"
        }
    }
}

private struct ScheduleWorkBlockSheet: View {
    @Environment(\.dismiss) private var dismiss
    let taskTitle: String
    let onSchedule: (Date, Date) -> Void

    @State private var start = Calendar.current.date(bySettingMinute: 0, second: 0, of: .now.addingTimeInterval(3600)) ?? .now.addingTimeInterval(3600)
    @State private var end = Calendar.current.date(bySettingMinute: 0, second: 0, of: .now.addingTimeInterval(7200)) ?? .now.addingTimeInterval(7200)

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Schedule work").font(.title2.weight(.semibold))
            Text(taskTitle).font(.headline)
            DatePicker("Start", selection: $start, displayedComponents: [.date, .hourAndMinute])
            DatePicker("End", selection: $end, displayedComponents: [.date, .hourAndMinute])
            Text("Weft will create one event in your default Apple Calendar. It will not read your existing events.")
                .font(.callout).foregroundStyle(.secondary)
            Spacer()
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Add to Calendar") {
                    onSchedule(start, end)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
                .disabled(end <= start)
            }
        }
        .padding(24)
    }
}

