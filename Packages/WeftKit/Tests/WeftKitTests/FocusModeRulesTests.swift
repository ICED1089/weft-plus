import Testing
@testable import WeftKit

struct FocusModeRulesTests {
    @Test func pomodoroUsesShortBreaksThenLongBreakOnConfiguredCycle() {
        let values = (1...5).map {
            FocusModeRules.pomodoroBreakMinutes(cycle: $0, cyclesBeforeLongBreak: 4,
                                                shortBreakMinutes: 5, longBreakMinutes: 15)
        }
        #expect(values == [5, 5, 5, 15, 5])
    }

    @Test func pomodoroConfigurationIsClampedToSafeMinimums() {
        #expect(FocusModeRules.pomodoroBreakMinutes(cycle: 1, cyclesBeforeLongBreak: 0,
                                                    shortBreakMinutes: 0, longBreakMinutes: 0) == 1)
        #expect(FocusModeRules.pomodoroBreakMinutes(cycle: 4, cyclesBeforeLongBreak: 4,
                                                    shortBreakMinutes: 5, longBreakMinutes: 0) == 1)
    }
}
