import Foundation
import Testing
import UserNotifications
@testable import Eyeballs

/// Holds authorization completions until the test answers them, like an open system prompt.
final class MockNotificationScheduler: NotificationScheduling {
    var authorizationCompletions: [(Bool) -> Void] = []
    var addCallCount = 0
    var pending: [String: UNNotificationRequest] = [:]

    var pendingInterval: TimeInterval? {
        (pending["eyeballs.expiry"]?.trigger as? UNTimeIntervalNotificationTrigger)?.timeInterval
    }

    func requestAuthorization(completion: @escaping (Bool) -> Void) {
        authorizationCompletions.append(completion)
    }

    func add(_ request: UNNotificationRequest) {
        dispatchPrecondition(condition: .onQueue(.main))
        addCallCount += 1
        pending[request.identifier] = request
    }

    func removePendingRequest(withIdentifier identifier: String) {
        pending[identifier] = nil
    }

    /// Answers every outstanding request from a background thread, then waits for the main queue to drain.
    @MainActor
    func answerAuthorization(granted: Bool) async {
        let completions = authorizationCompletions
        authorizationCompletions = []
        await withCheckedContinuation { continuation in
            DispatchQueue.global().async {
                completions.forEach { $0(granted) }
                DispatchQueue.main.async { continuation.resume() }
            }
        }
    }
}

// Serialized because pumping the main run loop also ticks timers owned by tests running in parallel.
@Suite("TimerManager Tests", .serialized)
struct TimerManagerTests {

    @Test("Activate sets active timed state")
    func activateWithSeconds() {
        let mock = MockSleepManager()
        let manager = TimerManager(sleepManager: mock)

        manager.activate(seconds: 600)

        #expect(manager.isActive == true)
        #expect(manager.isIndefinite == false)
        #expect(manager.countdown.formatted == "10:00")
        #expect(manager.countdown.short == "0:10")
        #expect(mock.enableCallCount == 1)

        manager.deactivate()
    }

    @Test("Activate deactivates previous session first")
    func activateDeactivatesPrevious() {
        let mock = MockSleepManager()
        let manager = TimerManager(sleepManager: mock)

        manager.activate(seconds: 600)
        manager.activate(seconds: 300)

        #expect(manager.isActive == true)
        #expect(manager.countdown.formatted == "5:00")
        #expect(mock.enableCallCount == 2)
        #expect(mock.disableCallCount == 2)

        manager.deactivate()
    }

    @Test("Activate does nothing when sleep prevention fails")
    func activateFailsGracefully() {
        let mock = MockSleepManager()
        mock.shouldSucceed = false
        let manager = TimerManager(sleepManager: mock)

        manager.activate(seconds: 600)

        #expect(manager.isActive == false)
        #expect(manager.isIndefinite == false)
        #expect(manager.countdown.formatted.isEmpty)
        #expect(manager.countdown.short.isEmpty)
    }

    @Test("Activate indefinitely sets correct state")
    func activateIndefinitely() {
        let mock = MockSleepManager()
        let manager = TimerManager(sleepManager: mock)

        manager.activateIndefinitely()

        #expect(manager.isActive == true)
        #expect(manager.isIndefinite == true)
        #expect(manager.countdown.formatted.isEmpty)
        #expect(mock.enableCallCount == 1)

        manager.deactivate()
    }

    @Test("Activate indefinitely fails gracefully")
    func activateIndefinitelyFails() {
        let mock = MockSleepManager()
        mock.shouldSucceed = false
        let manager = TimerManager(sleepManager: mock)

        manager.activateIndefinitely()

        #expect(manager.isActive == false)
        #expect(manager.isIndefinite == false)
    }

    @Test("Add time to timed session increases remaining time")
    func addTimeToTimedSession() {
        let mock = MockSleepManager()
        let manager = TimerManager(sleepManager: mock)

        manager.activate(seconds: 600)
        manager.addTime(seconds: 300)

        #expect(manager.countdown.formatted == "15:00")
        #expect(manager.isIndefinite == false)

        manager.deactivate()
    }

    @Test("Add time to indefinite session converts to timed")
    func addTimeToIndefiniteSession() {
        let mock = MockSleepManager()
        let manager = TimerManager(sleepManager: mock)

        manager.activateIndefinitely()
        manager.addTime(seconds: 600)

        #expect(manager.isIndefinite == false)
        #expect(manager.countdown.formatted == "10:00")
        #expect(manager.isActive == true)

        manager.deactivate()
    }

    @Test("Deactivate resets all state")
    func deactivateResetsState() {
        let mock = MockSleepManager()
        let manager = TimerManager(sleepManager: mock)

        manager.activate(seconds: 600)
        manager.deactivate()

        #expect(manager.isActive == false)
        #expect(manager.isIndefinite == false)
        #expect(manager.countdown.formatted.isEmpty)
        #expect(mock.disableCallCount == 2)
    }

    @Test("Deactivate from indefinite resets all state")
    func deactivateFromIndefinite() {
        let mock = MockSleepManager()
        let manager = TimerManager(sleepManager: mock)

        manager.activateIndefinitely()
        manager.deactivate()

        #expect(manager.isActive == false)
        #expect(manager.isIndefinite == false)
        #expect(manager.countdown.formatted.isEmpty)
        #expect(mock.disableCallCount == 2)
    }

    @Test("Countdown formats minutes and seconds")
    func formatMinutesSeconds() {
        let countdown = CountdownState()

        countdown.update(125)

        #expect(countdown.formatted == "2:05")
        #expect(countdown.short == "0:02")
    }

    @Test("Countdown formats hours minutes and seconds")
    func formatHoursMinutesSeconds() {
        let countdown = CountdownState()

        countdown.update(3661)

        #expect(countdown.formatted == "1:01:01")
        #expect(countdown.short == "1:01")
    }

    @Test("Countdown formats zero")
    func formatZero() {
        let countdown = CountdownState()

        countdown.update(0)

        #expect(countdown.formatted == "0:00")
        #expect(countdown.short == "0:00")
    }

    @Test("Countdown formats exactly one hour")
    func formatExactlyOneHour() {
        let countdown = CountdownState()

        countdown.update(3600)

        #expect(countdown.formatted == "1:00:00")
        #expect(countdown.short == "1:00")
    }

    @Test("Timer counts down")
    @MainActor
    func timerCountsDown() {
        let mock = MockSleepManager()
        let manager = TimerManager(sleepManager: mock)

        manager.activate(seconds: 3)
        pumpRunLoop(for: 1.5)

        #expect(manager.countdown.formatted == "0:02" || manager.countdown.formatted == "0:01")
        #expect(manager.isActive == true)

        manager.deactivate()
    }

    @Test("Timer auto-deactivates at zero")
    @MainActor
    func timerAutoDeactivates() {
        let mock = MockSleepManager()
        let manager = TimerManager(sleepManager: mock)

        manager.activate(seconds: 1)
        pumpRunLoop(for: 1.5)

        #expect(manager.isActive == false)
        #expect(manager.countdown.formatted.isEmpty)
    }

    @Test("Releasing an active manager ends sleep prevention")
    func deinitEndsSleepPrevention() {
        let mock = MockSleepManager()
        var manager: TimerManager? = TimerManager(
            sleepManager: mock,
            notificationScheduler: MockNotificationScheduler()
        )

        manager?.activateIndefinitely()
        #expect(mock.isAssertionActive)

        manager = nil
        #expect(!mock.isAssertionActive)
    }

    // MARK: - Notifications

    @Test("No authorization request without a warning to schedule")
    @MainActor
    func noAuthorizationWithoutWarning() {
        let notifications = MockNotificationScheduler()
        let manager = TimerManager(sleepManager: MockSleepManager(), notificationScheduler: notifications)
        #expect(notifications.authorizationCompletions.isEmpty)

        manager.activateIndefinitely()
        #expect(notifications.authorizationCompletions.isEmpty)

        manager.activate(seconds: 60)
        #expect(notifications.authorizationCompletions.isEmpty)

        manager.deactivate()
    }

    @Test("Timed session schedules warning only once authorized")
    @MainActor
    func timedSessionSchedulesAfterAuthorization() async {
        let notifications = MockNotificationScheduler()
        let manager = TimerManager(sleepManager: MockSleepManager(), notificationScheduler: notifications)

        manager.activate(seconds: 600)
        #expect(notifications.authorizationCompletions.count == 1)
        #expect(notifications.addCallCount == 0)

        await notifications.answerAuthorization(granted: true)
        #expect(notifications.addCallCount == 1)
        #expect(notifications.pendingInterval == 540)

        manager.deactivate()
        #expect(notifications.pending.isEmpty)
    }

    @Test("Converting indefinite session to timed requests authorization")
    @MainActor
    func addTimeToIndefiniteRequestsAuthorization() async {
        let notifications = MockNotificationScheduler()
        let manager = TimerManager(sleepManager: MockSleepManager(), notificationScheduler: notifications)

        manager.activateIndefinitely()
        #expect(notifications.authorizationCompletions.isEmpty)
        manager.addTime(seconds: 600)
        #expect(notifications.authorizationCompletions.count == 1)

        await notifications.answerAuthorization(granted: true)
        #expect(notifications.pendingInterval == 540)

        manager.deactivate()
    }

    @Test("Denied authorization leaves timer running")
    @MainActor
    func deniedAuthorizationKeepsTimer() async {
        let notifications = MockNotificationScheduler()
        let manager = TimerManager(sleepManager: MockSleepManager(), notificationScheduler: notifications)

        manager.activate(seconds: 600)
        await notifications.answerAuthorization(granted: false)

        #expect(notifications.addCallCount == 0)
        #expect(manager.isActive == true)
        #expect(manager.countdown.formatted.isEmpty == false)

        manager.deactivate()
    }

    @Test("Authorization granted after deactivate or switch to indefinite schedules nothing")
    @MainActor
    func staleAuthorizationSchedulesNothing() async {
        let notifications = MockNotificationScheduler()
        let manager = TimerManager(sleepManager: MockSleepManager(), notificationScheduler: notifications)

        manager.activate(seconds: 600)
        manager.deactivate()
        await notifications.answerAuthorization(granted: true)
        #expect(notifications.addCallCount == 0)

        manager.activate(seconds: 600)
        manager.activateIndefinitely()
        await notifications.answerAuthorization(granted: true)
        #expect(notifications.addCallCount == 0)

        manager.deactivate()
    }

    @Test("Changes while authorization is pending schedule one up-to-date warning")
    @MainActor
    func changesWhileAuthorizationPending() async {
        let notifications = MockNotificationScheduler()
        let manager = TimerManager(sleepManager: MockSleepManager(), notificationScheduler: notifications)

        manager.activate(seconds: 600)
        manager.activate(seconds: 300)
        manager.addTime(seconds: 900)
        await notifications.answerAuthorization(granted: true)

        #expect(notifications.addCallCount == 1)
        #expect(notifications.pendingInterval == 1140)

        manager.deactivate()
    }

    @Test("Warning accounts for time elapsed while authorization was pending")
    @MainActor
    func warningAccountsForElapsedTime() async throws {
        let notifications = MockNotificationScheduler()
        let manager = TimerManager(sleepManager: MockSleepManager(), notificationScheduler: notifications)

        manager.activate(seconds: 600)
        pumpRunLoop(for: 1.5)
        await notifications.answerAuthorization(granted: true)

        let interval = try #require(notifications.pendingInterval)
        #expect(interval < 540)
        #expect(interval > 500)

        manager.deactivate()
    }

    @Test("No warning when its time passes while authorization is pending")
    @MainActor
    func warningTimePassedWhilePending() async {
        let notifications = MockNotificationScheduler()
        let manager = TimerManager(sleepManager: MockSleepManager(), notificationScheduler: notifications)

        manager.activate(seconds: 61)
        pumpRunLoop(for: 1.5)
        await notifications.answerAuthorization(granted: true)

        #expect(notifications.addCallCount == 0)
        #expect(manager.isActive == true)

        manager.deactivate()
    }

    @MainActor
    private func pumpRunLoop(for duration: TimeInterval) {
        let deadline = Date().addingTimeInterval(duration)
        while Date() < deadline {
            RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        }
    }
}
