# Phase 4: private analysis export

## Implemented

- Markdown analysis pack export for ChatGPT Web and other chat tools.
- User-selected date range.
- Activity totals by application and category.
- Optional detailed activity timeline.
- Optional website-domain breakdown.
- Optional project, task, goal and manual time-entry data.
- Activity durations and timestamps are clipped to the selected period.
- The existing raw CSV export remains available as a separate, clearly labelled option.

## Privacy defaults

- Activity summary only; detailed timeline is off by default.
- Website domains are off by default.
- Project/task/goal and manual time records are off by default and must be explicitly enabled.
- Window titles and full URLs are not included in the analysis pack.
- Page contents, screenshots, keystrokes, form values and clipboard contents are not collected or exported.
- The file is generated locally and saved only to the path the user chooses.
- The raw CSV export is intentionally unchanged and contains window titles and full URLs; users are told to review it before sharing.

## Current scope

This is a file-based handoff. ChatGPT Web can analyse the file after the user uploads it. It does not provide direct access to the Mac or the local database.

The local MCP/CLI interface, approval-gated write tools, audit history and undo are not implemented in this phase.

## Verify on a Mac

1. Open Settings → Data.
2. Select a short date range and export with default privacy settings.
3. Confirm the Markdown contains application/category totals but no titles or domains.
4. Enable domains and export again. Confirm only domain names appear, not full URLs.
5. Enable detailed activity. Confirm each segment is clipped to the selected date range.
6. Disable projects/tasks/goals and manual entries. Confirm those sections are omitted.
7. Export the raw CSV separately and confirm the warning makes clear it includes titles and full URLs.
8. Open the Markdown in a text editor and inspect it before uploading to a chat tool.

Run the repository's macOS workflow to execute the WeftKit tests, generate the Xcode project and build the app.
