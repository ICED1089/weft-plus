# Phase 4: privacy-filtered productivity export

## Analysis pack

The Data settings page can export a Markdown file for ChatGPT or another analysis tool. It is generated from the local Weft database and saved through a native macOS save panel. Weft does not upload it.

The default export contains only activity summaries by application and category. Every optional section starts disabled:

- Detailed activity timeline
- Website domains
- Projects, tasks and goals
- Manual time entries
- Coding-agent time

The selected date range is inclusive. Automatic activity segments are clipped to the range before totals are calculated.

## Optional data and privacy

- Website domains are included only when selected. Full URLs are never included in the analysis pack.
- Window titles are never included in the analysis pack.
- Project/task/goal export is a current snapshot, not historical state. It preserves nested project/task/goal links, due dates, goal horizons and progress. Task notes and goal details are included when this option is enabled.
- Manual entries are selected by their start date. Their full recorded duration is included if they cross the selected date boundary. Manual notes are included when this option is enabled.
- Coding-agent export includes top-level agent type, project name and elapsed time. It excludes subagent spans to avoid double-counting. Time is summed across sessions, so parallel agents can exceed wall-clock time. It never includes prompts, responses, session titles, raw folder paths or host names.
- The analysis pack does not include page contents, screenshots, keystrokes or form values.
- If a local database fetch fails, export stops with an error instead of creating a misleading empty report.

## Raw CSV

The existing raw CSV export remains available as a separate option. It includes app names, window titles and full URLs. Review it before sharing. The privacy-filtered Markdown export is the safer default for external analysis.

## Verification on macOS

1. Open Settings → Data.
2. Export the analysis pack with all optional sections disabled. Confirm that it contains only application/category summaries and no domains, titles, URLs, tasks, notes, manual entries or agent data.
3. Enable website domains. Confirm only domains appear, not full URLs.
4. Enable detailed activity. Confirm segment times and durations are clipped to the selected date range.
5. Enable project/task/goal data. Confirm current project/task/goal records appear and task notes are included.
6. Enable manual time entries. Confirm entries are selected by start date and their full recorded durations are shown.
7. Enable coding-agent time. Confirm agent type and project name totals appear. Confirm no prompts, responses, session titles or raw paths appear.
8. Compare the Markdown pack with the raw CSV. Confirm the CSV is clearly marked as containing titles and full URLs.
9. Temporarily test with a data-store error if practical. Confirm the export reports failure instead of writing an empty pack.

The export is a file the user chooses to share. It does not create a connection to ChatGPT, an MCP server or any other external tool.
