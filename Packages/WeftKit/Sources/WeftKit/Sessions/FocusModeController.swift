import Foundation
import Observation

/// Coordinates the existing session engine into a Pomodoro sequence. The SessionEngine
/// remains responsible for timers, persistence, distraction handling and summaries.
@MainActor
@Observable
public final class FocusModeController {
    @ObservationIgnored private let sessions: SessionEngine
    @ObservationIgnored private let preferences: Preferences

    public private(set) var completedFocusCycles = 0
    public private(set) var isPomodoroSequence = false

    public init(sessions: SessionEngine, preferences: Preferences) {
        self.sessions = sessions
        self.preferences = preferences
    }

    public func defaultMinutes(for kind: SessionKind) -> Int {
        preferences.defaultMinutes(for: kind)
    }

    public func start(_ kind: SessionKind, minutes: Int? = nil) {
        // Mark the old sequence inactive before SessionEngine finishes a currently running
        // session. Its onEnd callback must not start an automatic break during replacement.
        isPomodoroSequence = false
        if kind == .focus {
            sessions.start(kind, minutes: minutes ?? preferences.defaultMinutes(for: kind))
            if preferences.focusMode == .pomodoro {
                completedFocusCycles = 0
                isPomodoroSequence = true
            }
        } else {
            sessions.start(kind, minutes: minutes ?? preferences.defaultMinutes(for: kind))
        }
    }

    public func sessionEnded(_ summary: SessionSummary) {
        guard preferences.focusMode == .pomodoro, isPomodoroSequence else {
            isPomodoroSequence = false
            return
        }
        guard summary.completed else {
            isPomodoroSequence = false
            return
        }

        switch summary.kind {
        case .focus:
            completedFocusCycles += 1
            let minutes = FocusModeRules.pomodoroBreakMinutes(
                cycle: completedFocusCycles,
                cyclesBeforeLongBreak: preferences.pomodoroCyclesBeforeLongBreak,
                shortBreakMinutes: preferences.pomodoroShortBreakMinutes,
                longBreakMinutes: preferences.pomodoroLongBreakMinutes
            )
            sessions.start(.breakTime, minutes: minutes)
        case .breakTime:
            sessions.start(.focus, minutes: preferences.pomodoroFocusMinutes)
        case .meeting:
            isPomodoroSequence = false
        }
    }
}
