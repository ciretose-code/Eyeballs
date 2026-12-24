import SwiftUI

@main
struct EyeballsApp: App {
    private let timerManager: TimerManager
    private let launchAtLoginManager: LaunchAtLoginManager
    private let releaseCheckManager: ReleaseCheckManager
    private let statusItemController: StatusItemController

    init() {
        let timerManager = TimerManager()
        let launchAtLoginManager = LaunchAtLoginManager()
        let releaseCheckManager = ReleaseCheckManager()

        self.timerManager = timerManager
        self.launchAtLoginManager = launchAtLoginManager
        self.releaseCheckManager = releaseCheckManager
        statusItemController = StatusItemController(
            timerManager: timerManager,
            launchAtLoginManager: launchAtLoginManager,
            releaseCheckManager: releaseCheckManager
        )

        // The test bundle runs inside this app, so skip the live GitHub check while testing.
        if !Self.isHostingTests {
            releaseCheckManager.startAutomaticChecks()
        }
    }

    private static var isHostingTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}
