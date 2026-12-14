import SwiftData
import SwiftUI
import WeftKit

struct WorkView: View {
    @Environment(AppModel.self) private var model
    @Query(sort: \WorkProject.createdAt, order: .forward) private var projects: [WorkProject]
    @Query(sort: \WorkTask.createdAt, order: .reverse) private var tasks: [WorkTask]
    @Query(sort: \WorkTimeEntry.start, order: .reverse) private var entries: [WorkTimeEntry]

    @State private var selectedProjectID: String?
    @State private var selectedTaskID: String?
    @State private var newProjectName = ""
    @State private var newTaskTitle = ""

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
                projectAndTaskCreation
                taskList
                recentTimeEntries
            }
            .padding(24)
            .frame(maxWidth: 900, alignment: .leading)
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

    private var projectAndTaskCreation: some View {
        HStack(alignment: .top, spacing: 16) {
            GroupBox("Projects") {
                VStack(alignment: .leading, spacing: 8) {
                    TextField("Project name", text: $newProjectName)
                        .textFieldStyle(.roundedBorder)
                    Button("Add project", action: addProject)
                        .disabled(newProjectName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    ForEach(projects.filter { !$0.isArchived }, id: \.id) { project in
                        Button {
                            selectedProjectID = project.id
                            selectedTaskID = nil
                        } label: {
                            HStack {
                                Text(project.name)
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
                    Text("Tasks support priorities, estimates, due dates and nesting in the data model. The full planner is a later milestone.")
                        .font(.caption).foregroundStyle(.secondary)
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
                            Button("Complete") {
                                task.completedAt = .now
                                try? model.container.mainContext.save()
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
        let project = WorkProject(name: name)
        model.container.mainContext.insert(project)
        try? model.container.mainContext.save()
        selectedProjectID = project.id
        newProjectName = ""
    }

    private func addTask() {
        let title = newTaskTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        let task = WorkTask(title: title, projectID: selectedProjectID)
        model.container.mainContext.insert(task)
        try? model.container.mainContext.save()
        selectedTaskID = task.id
        newTaskTitle = ""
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
