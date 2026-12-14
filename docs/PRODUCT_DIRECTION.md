# Product direction: Weft base + selected Bearing and Super Productivity capabilities

Status: architecture and feature plan. This document does not claim that the planned features have been implemented.

## Product definition

Build a local-first macOS work tracker on Weft's native, event-driven tracking architecture. Combine automatic activity history with manual time tracking, projects and tasks, planning, goals, calendars, focus controls, and an agent-assisted review workflow.

The product should answer four questions:

1. What did I spend time doing?
2. Which project, task or goal did that work support?
3. What did I plan to do, and what actually happened?
4. What should I change next?

Weft remains the foundation. Bearing and Super Productivity are feature and algorithm references, not replacement application architectures.

## Decisions from product owner

- **Tracking:** one master switch to pause/resume all automatic tracking, plus independent switches for applications, browser metadata and optional page-text capture. Default scope is all normal foreground apps and supported browser activity.
- **Browser context:** collect app, window title, active tab title, URL/domain and tab/workspace/group identity. Capture a small text sample only for local classification, behind a separate opt-in setting and per-site exclusions.
- **Time tracking:** automatic activity tracking and manual stopwatch/countdown/Pomodoro/Flowtime. Automatic activity produces editable suggestions; it must not silently become billable/project time.
- **Storage:** local-only. No required account, hosted database, telemetry or cloud sync. Export is user-initiated. Calendar providers may receive their normal API requests when connected, but the product has no intermediary sync server.
- **AI/agent workflow:** no required API key. Keep local rules and optional on-device classification. Support export to ChatGPT Web and other chat tools, and a local agent interface for harnesses that support MCP or a local CLI. An agent may analyse and propose changes; applying changes must be visible and permissioned.
- **Planning:** support nested projects/folders, task groups and saved Ardia tab workspaces/groups.
- **Goals:** support daily, weekly, short-term, seasonal, long-term and yearly goals, with parent/child relationships and measurable progress.
- **Calendars:** select individual Apple and Google calendars for display. Support individual Apple Reminders lists. Calendar visibility is separate from the calendar used to create new time blocks.

## What Weft already provides

Keep and extend these existing foundations:

- Native SwiftUI macOS application and Swift 6 codebase.
- SwiftData local persistence.
- Event-driven tracking through NSWorkspace and Accessibility notifications, with a slow heartbeat and idle/sleep/lock handling.
- App name, window title and active URL capture for its supported browsers.
- Rule-based classification, user rules, cached classifications, optional Apple on-device model classification, review of unknown activity.
- Activity segments, work streams, daily/weekly reports, focus scoring and summaries.
- Focus, meeting and break sessions, distraction guard, break reminders and work-hours alerts.
- Coding-agent session tracking for supported local agent logs and HAPI.
- CSV export and local data storage.

Important current limitation: Weft's BrowserURLProvider supports a fixed list of browser bundle IDs. Ardia is not currently in that list. Weft records the current active URL for supported browsers; it is not yet a complete historical tab/workspace manager.

## What to port from Bearing

Port behaviour and data concepts into Weft's existing architecture. Do not copy Bearing's app shell or duplicate its activity tracker.

- Manual stopwatch with pause/resume and elapsed-time recording.
- Countdown timer and configurable Pomodoro rounds, short breaks and long breaks.
- Manual time entries linked to a project, task and goal.
- Projects, subprojects, tasks, notes and goal relationships.
- Calendar time blocks and planned-versus-actual reporting.
- AI coach workflows, redesigned as an agent-agnostic export and local-tool interface rather than a feature that requires a proprietary API key.
- Existing app/site blocking behaviour, adapted to Weft's session and category services.

## What to learn from Super Productivity

Super Productivity is MIT-licensed and has useful independent algorithms and product patterns. Its application is Angular/TypeScript with RxJS, NgRx and Electron; its UI, state store and desktop shell are not suitable for direct inclusion in a native SwiftUI app.

### High-value features to port or reimplement

| Area | Useful capability | Planned treatment |
|---|---|---|
| Task model | Subtasks, parent tasks, priorities, estimates, due dates, deadlines, reminders, attachments | Design a native SwiftData model with equivalent concepts |
| Projects and tags | Project/task grouping, tags, colors, icons, backlog | Port the useful information architecture |
| Boards | Kanban and Eisenhower Matrix | Add after the task model is stable |
| Recurrence | Daily, weekly, monthly, yearly and after-completion rules; previews and pause/resume | Port recurrence rules and edge-case tests, not Angular components |
| Planner | Day/week schedule, drag/drop timeboxing, task splitting, capacity and overlap handling | Reimplement in SwiftUI using native calendar data |
| Time tracking | Task-specific time, work sessions, start/end, break data, historical totals | Use as a reference for manual time-entry accounting |
| Worklog export | Group by date, task, parent task or individual worklog; configurable columns and rounding | Port useful export logic and tests |
| Focus | Pomodoro, Flowtime, countdown, configurable break ratios/rules and long-break cycles | Port the pure timing algorithms |
| Metrics | Daily evaluation, focus-session history, energy and impact check-ins | Add to daily/weekly review |
| Backups | Rotating backups, validation, restore summaries and protection against replacing good data with empty/corrupt data | Reimplement locally |
| Productivity UI | Quick task entry, keyboard shortcuts, notes, attachments and bookmarks | Adopt selectively where it improves speed |

### Code reuse and licensing

Both Weft and Super Productivity use the MIT licence. We may reuse selected Super Productivity source code, subject to retaining its copyright and licence notices for copied portions.

Prefer porting small, self-contained algorithms with their tests. Good candidates include:

- Pomodoro/Flowtime strategy calculations.
- Recurrence date calculation and preview rules.
- Schedule overlap/capacity calculations.
- Worklog grouping, rounding and CSV safety.
- Backup validation and recovery-selection logic.

Do not import Angular, RxJS, NgRx, Electron, the Super Productivity plugin runtime, or its sync server into Weft. Do not copy a large subsystem before confirming that its data model and edge cases fit this product. Record the original source path and commit in THIRD_PARTY_NOTICES.md whenever code is directly copied or adapted substantially.

### Features deliberately deferred

Do not initially port Jira/GitHub/GitLab/Linear/Redmine issue integrations, team workflows, Android/iOS clients, cloud sync, self-hosted sync infrastructure or the full plugin ecosystem. They add substantial scope and do not solve the current Mac tracking problem. Revisit only when there is a clear use case.

## Custom feature: Ardia integration

Build an Ardia adapter inside the browser-tracking layer.

Requirements:

- Read Ardia's active tabs, tab titles, URLs, windows, profiles, pinned tabs and nested tab groups/workspaces.
- Show the actual Ardia group/folder hierarchy in the selection UI; do not flatten it into a plain list.
- Save named workspaces such as Research, Outreach, Development and Personal.
- Track the active tab and its time interval. Background tabs do not accumulate active-use time.
- Associate tab activity with its group/workspace and browser window.
- Provide focus allowlists by individual tab, group or saved workspace.
- Preserve existing tabs and their contents when enforcing a focus session.
- Release restrictions on pause, break, session end, app exit or browser disconnection.
- Use Ardia's event stream and native pre-opening/navigation hooks where available. Use a slow reconciliation only as a recovery mechanism, not a five-second process-spawning loop.
- Treat enforcement as best-effort, not a security boundary. Test blank tabs, links opened in new tabs, multiple windows, profile switches, sleeping tabs, private windows and browser restarts.

Use the official Ardia CLI/plugin interfaces. Do not modify Ardia's source or persistent browser configuration as part of the first integration.

## Custom feature: activity capture and privacy

### Capture model

Record foreground activity as time-bounded segments. A segment may contain:

- Application bundle ID and display name.
- Window title.
- Browser URL and domain.
- Browser tab ID, tab title, window ID and group/workspace path where available.
- Start/end timestamps and idle/away state.
- Category, classification source and confidence.
- Optional project/task association.

Only the active foreground app/tab accrues time. Switching away closes or suspends the current segment. Do not count background tabs as active time.

### Optional page-text samples

Page text is a separate permission and setting, not a default part of basic tracking.

- Capture only a small bounded sample from the main page content for local classification.
- Enable it globally and per site; provide domain/app exclusions and a pause control.
- Do not capture passwords, form values, text fields, keystrokes, screenshots or clipboard contents.
- Do not store full page bodies by default. Prefer processing the sample in memory, retaining only classification, confidence and a short user-visible explanation.
- Show the user what data categories are collected and provide a delete/export control.
- Never send captured text to a remote model automatically.

### Tracking controls

Provide a prominent master automatic-tracking toggle. Add separate controls for app/window tracking, browser metadata and optional page-text samples. Respect macOS idle, sleep, screen lock and tracking-pause state. Keep permissions explicit and explain why Accessibility and browser automation access are required.

## Custom feature: automatic time entries

Keep automatic activity segments and manual time entries as separate records.

- Activity segments describe what was observed.
- Manual time entries describe work the user deliberately assigns to a project/task.
- The app may suggest time entries by grouping related activity, but the user can edit, merge, split, assign or reject them.
- Never double-count automatic activity and a manual timer.
- Preserve source segment references so the user can inspect why an entry was suggested.
- Support rounding and export only when the user chooses those settings.

## Custom feature: goals and planning

Use one hierarchical goal model rather than six unrelated goal systems.

Suggested fields: title, description, horizon, parent goal, start/end dates, measurable target, unit, progress rule, status and review notes.

Supported horizons:

- Daily
- Weekly
- Short-term
- Seasonal
- Long-term
- Yearly

Goals may roll up progress from child goals, tasks and approved time entries. Do not assume that hours alone measure progress; allow a measurable outcome such as completed tasks, shipped work or revenue target. Provide daily/weekly review and planned-versus-actual time.

## Custom feature: calendars and reminders

- Apple Calendar: EventKit; list calendars individually and let the user choose which calendars appear.
- Google Calendar: retain a provider adapter and select individual calendars. Keep OAuth secrets in Keychain and all app data locally.
- Apple Reminders: EventKit reminder permission; select individual reminder lists and choose which lists are visible.
- Keep calendar visibility, default write calendar and task/reminder list selection as separate settings.
- Avoid continuous high-frequency calendar polling. Refresh on provider notifications or a sensible interval.

## Custom feature: external AI and agent access without API keys

The AI coach must not depend on an API key or a built-in remote model.

Provide three levels:

1. **Export for chat tools:** create a user-reviewed Markdown/CSV/JSON analysis pack for ChatGPT Web, Claude, T3 Code or another chat interface. Let the user choose date range and data categories, preview the export, redact titles/domains and save or copy it.
2. **Local agent interface:** expose a local MCP server and/or CLI for agent harnesses that support local tools. Start read-only with activity summaries, timelines, uncategorized segments, projects, tasks, goals and time-entry suggestions.
3. **Permissioned actions:** allow a connected agent to propose category changes, project/task assignments and time-entry edits. Show a diff and ask for user approval before applying changes. Keep an audit trail and provide undo.

ChatGPT Web can analyse an uploaded export; it must not be represented as having direct access to the Mac or local database. Direct local control is available only through a harness that supports the local MCP/CLI connection and is explicitly granted access.

## Performance and reliability requirements

- Keep Weft's event-driven tracker. Do not introduce tight polling loops.
- Keep browser process launches off the main thread and use timeouts.
- Read browser state on events; cache it and reconcile slowly to recover missed events.
- Debounce noisy title changes and batch SwiftData writes.
- Run classification, report rollups, text processing and exports away from the UI thread.
- Avoid re-rendering the full timeline on every second-level tick.
- Store only the metadata needed for reports; keep raw page samples transient by default.
- Add instrumentation for CPU, memory, wakeups, process launches, database writes and event-to-segment latency.
- Set performance budgets only after measuring a clean baseline on Apple Silicon.

## Implementation sequence

### Phase 0 — repository and baseline

- Keep this repository as the only source of truth.
- Record the upstream Weft commit and preserve upstream attribution.
- Build and run the unmodified fork; run WeftKit tests.
- Capture idle and active CPU/memory baselines.
- Add a feature matrix and migration notes before changing the data model.

### Phase 1 — reliable automatic tracking

- Add a master tracking toggle and per-source controls.
- Add Ardia support using its supported CLI/event APIs.
- Capture tab IDs, titles, URLs, windows and nested groups.
- Replace flat tab selection with a hierarchical workspace picker.
- Add saved focus workspaces and session allowlists.
- Verify event-driven performance and safe session release.

### Phase 2 — task and manual time foundation

- Add projects/folders, tasks, subtasks, tags, priority, estimate, due date, deadline and reminders.
- Add stopwatch, countdown, Pomodoro and Flowtime.
- Add manual time entries and source-linked automatic suggestions.
- Add tests for pause/resume, crashes, sleep, time-zone changes and overlapping records.

### Phase 3 — planning and goals

- Add the hierarchical goal model and daily/weekly/seasonal/yearly review.
- Add planner and timeboxing.
- Add individual Apple/Google calendar selection and Apple Reminders lists.
- Add recurring tasks and reminder scheduling.

### Phase 4 — classification and agent workflows

- Add optional bounded page-text samples with explicit exclusions.
- Improve local classification and correction/review workflows.
- Add privacy-filtered exports.
- Add local MCP/CLI read tools, then approval-gated write tools.
- Keep API keys optional and never required for the coach workflow.

### Phase 5 — reporting and polish

- Add worklog export, project/task reports, daily/weekly/monthly/yearly reviews.
- Add Kanban and Eisenhower views.
- Add local automatic backups and recovery.
- Profile and optimize before considering a language rewrite.

## Acceptance criteria

- Automatic tracking can be stopped immediately with one master toggle.
- No screenshots, keystrokes or form values are collected.
- Page-text capture is off until explicitly enabled and is controllable per site.
- Activity time is assigned only to the foreground app/tab.
- Ardia group/folder structure is visible and saved workspaces can be selected for focus.
- Existing browser tabs are not closed or discarded by focus enforcement.
- Manual timers and automatic activity do not double-count.
- Every automatic time-entry suggestion can be edited or rejected.
- Data remains on the Mac unless the user explicitly exports it or connects an external calendar provider.
- Agent write actions require approval and can be undone.
- The app remains responsive and event-driven during long tracking sessions.

## Reference repositories

- Weft base: https://github.com/tiann/weft
- This fork: https://github.com/ICED1089/weft-plus
- Bearing feature reference: https://github.com/tapariapurv/bearing
- Super Productivity: https://github.com/super-productivity/super-productivity
- Ardia: https://github.com/ardia-browser/ardia
- Ardia CLI/plugin source: https://github.com/ardia-browser/plugins/tree/main/plugins/cli
