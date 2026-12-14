import Foundation

/// Pure focus-mode calculations adapted from Super Productivity's Pomodoro and Flowtime
/// strategy concepts. Kept independent of SwiftUI and persistence for unit testing.
public enum FocusModeRules {
    /// Cycle is one-based: with four cycles before a long break, cycle 4 gets the long break.
    public static func pomodoroBreakMinutes(cycle: Int, cyclesBeforeLongBreak: Int,
                                            shortBreakMinutes: Int, longBreakMinutes: Int) -> Int {
        let interval = max(1, cyclesBeforeLongBreak)
        let duration = cycle > 0 && cycle % interval == 0 ? longBreakMinutes : shortBreakMinutes
        return max(1, duration)
    }
}
