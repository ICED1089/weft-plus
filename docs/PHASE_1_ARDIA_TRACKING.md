# Phase 1: event-driven Ardia activity tracking

This phase adds Ardia as a first-class browser source in Weft.

## Implemented in this branch

- Reads Ardia's supported \`ardia tabs --json\` snapshot.
- Selects the active tab in the focused normal window and the shown profile.
- Preserves tab ID, window ID, profile ID, nested group/folder path and section in each activity segment.
- Uses Ardia's supported \`ardia events --json\` stream to wake the tracker on tab/window/profile changes.
- Keeps one long-lived event process and uses a 120 ms debounce. It does not spawn a CLI process on a fixed short interval.
- Uses a three-second timeout for individual tab snapshots and a 30-second reconnect after an event-stream failure.
- Adds a browser-tracking setting. The existing global tracking pause remains the master switch.
- Ardia private windows are omitted by Ardia's CLI. When no active normal tab can be resolved, Weft records generic Ardia app time without the window title or URL.

## Privacy and limitations

- Uses the default Ardia CLI URL output, which omits query strings and fragments.
- This phase records metadata only: app, tab title, URL, domain, tab/window/profile IDs and nested group path. It does not capture page text, screenshots, keystrokes or form values.
- Page-text sampling requires a separate opt-in browser integration and is deliberately not enabled here.
- The browser event stream depends on Ardia's Command Line plugin being installed and enabled. If it is unavailable, ordinary app/window tracking continues; Ardia tab metadata is unavailable.
- Only the active tab in the focused normal window is counted. Background tabs do not accumulate time.
- The current UI still shows activity through Weft's existing timeline. A dedicated hierarchical Ardia workspace picker and focus allowlisting are later phases.

## Verify

1. Enable Ardia → Settings → Plugins → Command Line.
2. Start Weft and grant Accessibility and Automation permissions as requested.
3. Open a normal Ardia window with multiple tabs, including nested groups.
4. Switch tabs and navigate. Confirm the active tab title/URL and group path create the right activity segments.
5. Switch to a different browser and a native app. Confirm the activity segments change correctly.
6. Open a private Ardia window. Confirm Weft records generic Ardia app time only, without a page title or URL.
7. Pause Weft tracking. Confirm no new segments are recorded and the Ardia event listener stops.
8. Resume tracking. Confirm the listener reconnects and tab tracking resumes.
9. Quit/reopen Ardia while Weft is running. Confirm the event listener reconnects without a short polling loop.
10. Compare CPU use at idle and while switching tabs. The event listener should remain mostly idle; tab snapshots should occur only after events and the existing slow heartbeat.

Run automated checks with:

\`\`\`sh
swift test --package-path Packages/WeftKit
xcodegen generate
xcodebuild -project Weft.xcodeproj -scheme Weft -derivedDataPath build/DerivedData CODE_SIGNING_ALLOWED=NO build
\`\`\`
