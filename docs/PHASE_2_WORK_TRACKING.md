# Phase 2: projects, tasks, goals and manual time

## Added in this phase

- Local WorkProject folders with parent IDs.
- Local WorkTask records with project/parent IDs, priority, estimate, due date, deadline, notes and completion.
- Hierarchical GoalRecord with daily, weekly, short-term, seasonal, long-term and yearly horizons.
- Manual WorkTimeEntry records linked to a project and/or task.
- A persisted stopwatch with start, pause, resume and stop.
- A Work page for basic project/task creation, goal creation and manual time history.
- Menu-bar elapsed-time display while a manual stopwatch is active.

## Timer behaviour

- The engine has no one-second background ticker. TimelineView updates the visible clock.
- The database is written on start, pause, resume and stop, not every second.
- The timer pauses when macOS goes to sleep.
- An unfinished timer is recovered as paused after Weft relaunch, so time while the app was closed is not silently counted.
- Manual entries are separate from automatic ActivitySegment records. This prevents double-counting. Automatic-to-manual suggestions and approval are a later phase.

## Current UI scope

The Work page currently supports top-level and nested project creation, tasks with parent tasks, priority, estimates, due dates and deadlines, task completion, hierarchical goals across all six horizons, manual goal progress, and a task/project stopwatch. Full drag-and-drop planning, recurring tasks, richer task editing and calendar integration are later milestones.

## Verification

Run WeftKit tests and the full macOS app build through the repository's GitHub Actions workflow. On a Mac, test:
1. Create a project and task, then start the stopwatch.
2. Pause, wait, resume and stop. Confirm paused time is excluded.
3. Confirm the entry appears in Recent manual time entries and persists after relaunch.
4. Start a timer and put the Mac to sleep. Confirm it is paused after wake.
5. Start a timer, quit Weft and relaunch. Confirm it resumes in the paused state rather than counting app downtime.
6. Create nested projects and goals at each horizon; confirm hierarchy and progress remain after relaunch.

No full Xcode installation is required locally if the app is built and packaged by the remote macOS workflow.
