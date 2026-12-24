import IOKit.pwr_mgt
import Testing
@testable import Eyeballs

@Suite("SleepManager Tests")
struct SleepManagerTests {

    @Test("Enable sleep prevention activates assertion")
    func enableSleepPrevention() {
        let manager = SleepManager()
        let result = manager.enableSleepPrevention()
        #expect(result == true)
        #expect(manager.isAssertionActive == true)
        manager.disableSleepPrevention()
    }

    @Test("Disable sleep prevention deactivates assertion")
    func disableSleepPrevention() {
        let manager = SleepManager()
        _ = manager.enableSleepPrevention()
        manager.disableSleepPrevention()
        #expect(manager.isAssertionActive == false)
    }

    @Test("Enable when already active returns true without creating new assertion")
    func enableWhenAlreadyActive() {
        let manager = SleepManager()
        _ = manager.enableSleepPrevention()
        let result = manager.enableSleepPrevention()
        #expect(result == true)
        #expect(manager.isAssertionActive == true)
        manager.disableSleepPrevention()
    }

    @Test("Disable when not active is a no-op")
    func disableWhenNotActive() {
        let manager = SleepManager()
        manager.disableSleepPrevention()
        #expect(manager.isAssertionActive == false)
    }

    @Test("Releasing an active manager releases its system assertion")
    func deinitReleasesAssertion() {
        var manager: SleepManager? = SleepManager()
        #expect(manager?.enableSleepPrevention() == true)
        let assertionID = manager?.assertionID ?? IOPMAssertionID(0)
        #expect(systemAssertionExists(assertionID))

        manager = nil
        #expect(!systemAssertionExists(assertionID))
    }

    // Looks up one assertion by ID, since parallel tests create others with the same name.
    private func systemAssertionExists(_ id: IOPMAssertionID) -> Bool {
        guard let properties = IOPMAssertionCopyProperties(id) else { return false }
        properties.release()
        return true
    }
}
