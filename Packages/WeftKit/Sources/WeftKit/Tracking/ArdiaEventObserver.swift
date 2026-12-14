import Foundation

/// One persistent Ardia event stream wakes the tracker on tab/window changes. It deliberately
/// avoids a short polling loop; a slow reconnect is used only after the CLI disconnects.
@MainActor
final class ArdiaEventObserver {
    var onChange: (() -> Void)?

    private var task: Task<Void, Never>?
    private var process: Process?
    private var debounce: Task<Void, Never>?

    func setEnabled(_ enabled: Bool) {
        if enabled {
            start()
        } else {
            stop()
        }
    }

    func start() {
        guard task == nil else { return }
        task = Task { [weak self] in await self?.run() }
    }

    func stop() {
        task?.cancel()
        task = nil
        debounce?.cancel()
        debounce = nil
        if let process, process.isRunning { process.terminate() }
        process = nil
    }

    private func scheduleChange() {
        debounce?.cancel()
        debounce = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(120))
            guard !Task.isCancelled, let self else { return }
            self.onChange?()
        }
    }

    private func run() async {
        let eventNames = [
            "tab.activated", "tab.navigated", "tab.opened", "tab.closed", "tab.moved",
            "window.focused", "window.opened", "window.closed", "profile.switched",
            "app.activated", "app.deactivated",
        ]

        while !Task.isCancelled {
            guard let executable = ArdiaBrowserProvider.executableURL() else {
                do { try await Task.sleep(for: .seconds(60)) } catch { return }
                continue
            }

            let pipe = Pipe()
            let child = Process()
            child.executableURL = executable
            child.arguments = ["events", "--json"] + eventNames
            child.standardInput = FileHandle.nullDevice
            child.standardOutput = pipe
            child.standardError = FileHandle.nullDevice

            do {
                try child.run()
                process = child
                scheduleChange()
                for try await _ in pipe.fileHandleForReading.bytes.lines {
                    guard !Task.isCancelled else { break }
                    scheduleChange()
                }
            } catch {
                // The CLI may be installed while its Ardia plugin is disabled or the browser
                // may be closed. Retry slowly; ordinary app/window tracking still works.
            }

            if child.isRunning { child.terminate() }
            if process === child { process = nil }
            guard !Task.isCancelled else { return }
            do { try await Task.sleep(for: .seconds(30)) } catch { return }
        }
    }
}
