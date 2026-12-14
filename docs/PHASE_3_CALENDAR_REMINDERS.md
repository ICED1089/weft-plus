# Phase 3: Apple Calendar and Reminders

## Implemented

- Apple Reminders export for an individual task.
- Repeated export updates the same reminder instead of creating duplicates. Weft first uses EventKit's local identifier, then falls back to the task's `weft://` URL if a full Calendar sync invalidates that identifier.
- Task title, notes, due date, priority and completion state are sent to Reminders.
- The reminder includes a \`weft://task?id=...\` link for returning to the task.
- Calendar scheduling creates a local WorkTimeBlock and one event in the user's default Apple Calendar.
- Calendar events also include a link back to the task.
- The Work page shows scheduled blocks and whether each one has a Calendar event.
- A Settings → Integrations page shows permission state and lets the user connect each service.

## Privacy and permissions

- Everything remains local in Weft. Apple Calendar and Reminders may sync their own records through the user's Apple account, but Weft has no backend and sends no data to an external service.
- Reminders needs full access because Weft updates existing items and can locate its own prior export if EventKit's local identifier changes.
- Calendar uses write-only access. Weft creates events in the default calendar but cannot read existing events, inspect availability or choose among calendars.
- Neither permission is requested at launch. Weft asks only after the user connects the service or performs the matching action.
- Sync is explicit. Weft does not push ordinary task edits automatically. It updates a linked reminder when you export the task or mark that task complete in Weft. It reads existing reminders only to find a prior item carrying the task's Weft URL; it does not import reminder changes into local task fields.
- Calendar blocks are created only when the user presses Add to Calendar.
- Repeated Reminders export updates one linked reminder. Each new Calendar schedule action creates a new event.

## macOS permissions

The app declares:
- \`NSRemindersFullAccessUsageDescription\`
- \`NSCalendarsWriteOnlyAccessUsageDescription\`

The app is not App Sandbox-enabled, so the sandbox-only Calendar entitlement is not required. If App Sandbox is enabled later, add Apple's Calendar personal-information entitlement.

## Verify on a Mac

1. Open Settings → Integrations and connect Apple Reminders.
2. Create a task with a due date and priority.
3. Use the task menu → Add / Update in Apple Reminders.
4. Repeat the action. Confirm the same reminder updates instead of duplicating.
5. Change the task due date and notes, then export again. Confirm the reminder updates.
6. Complete the task in Weft, export again, and confirm the reminder is marked complete.
7. Connect Calendar with write-only access.
8. Choose Schedule in Apple Calendar for a task. Confirm one event appears in the default calendar.
9. Confirm Weft's Scheduled work section shows the local block and Calendar link.
10. Confirm Weft cannot display or read existing Calendar events.
11. Deny either permission and confirm ordinary tracking, tasks and stopwatch still work.
12. Click a task link from Calendar or Reminders and confirm macOS opens Weft.

Run:

\`\`\`sh
swift test --package-path Packages/WeftKit
xcodegen generate
xcodebuild -project Weft.xcodeproj -scheme Weft -derivedDataPath build/DerivedData build
\`\`\`
