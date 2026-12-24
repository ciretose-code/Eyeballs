import Foundation
import Testing
@testable import Eyeballs

@Suite("Release Check Tests")
struct ReleaseCheckManagerTests {

    @Test("App release version appends build number to short version")
    func appReleaseVersionUsesBuildNumber() {
        let version = AppReleaseVersion(shortVersion: "1.1", buildVersion: "5")

        #expect(version?.displayString == "1.1.5")
    }

    @Test("Release versions compare numerically")
    func releaseVersionsCompareNumerically() {
        let currentVersion = ReleaseVersion(string: "v1.1.5")
        let olderVersion = ReleaseVersion(string: "1.1.4")
        let shorterVersion = ReleaseVersion(string: "1.1")

        #expect(currentVersion != nil)
        #expect(olderVersion != nil)
        #expect(shorterVersion != nil)
        #expect(currentVersion! > olderVersion!)
        #expect(currentVersion! > shorterVersion!)
    }

    @Test("Update check reports available release")
    func updateAvailable() async throws {
        let currentVersion = try #require(AppReleaseVersion(shortVersion: "1.1", buildVersion: "4"))
        let checker = try GitHubReleaseChecker(
            currentVersion: currentVersion,
            fetcher: MockReleaseFetcher(json: """
            {
              "tag_name": "v1.1.5",
              "html_url": "https://github.com/ciretose-code/Eyeballs/releases/tag/v1.1.5"
            }
            """)
        )

        let outcome = try await checker.checkForUpdates()

        #expect(outcome == .updateAvailable(
            currentVersion: "1.1.4",
            latestVersion: "1.1.5",
            releasePage: URL(string: "https://github.com/ciretose-code/Eyeballs/releases/tag/v1.1.5")!
        ))
    }

    @Test("Update check reports current version when already up to date")
    func updateNotNeeded() async throws {
        let currentVersion = try #require(AppReleaseVersion(shortVersion: "1.1", buildVersion: "5"))
        let checker = try GitHubReleaseChecker(
            currentVersion: currentVersion,
            fetcher: MockReleaseFetcher(json: """
            {
              "tag_name": "v1.1.5",
              "html_url": "https://github.com/ciretose-code/Eyeballs/releases/tag/v1.1.5"
            }
            """)
        )

        let outcome = try await checker.checkForUpdates()

        #expect(outcome == .upToDate(currentVersion: "1.1.5"))
    }

    @Test("Update check fails for invalid release tag")
    func invalidReleaseTag() async throws {
        let currentVersion = AppReleaseVersion(shortVersion: "1.1", buildVersion: "5")
        let checker = try GitHubReleaseChecker(
            currentVersion: currentVersion!,
            fetcher: MockReleaseFetcher(json: """
            {
              "tag_name": "latest",
              "html_url": "https://github.com/ciretose-code/Eyeballs/releases/tag/latest"
            }
            """)
        )

        await #expect(throws: ReleaseCheckError.invalidReleaseVersion("latest")) {
            try await checker.checkForUpdates()
        }
    }

    @Test("Update check accepts release pages in this repository", arguments: [
        "https://github.com/ciretose-code/Eyeballs/releases/tag/v1.1.5",
        "https://www.github.com/ciretose-code/Eyeballs/releases/tag/v1.1.5",
        "HTTPS://GitHub.com/ciretose-code/Eyeballs/releases/tag/v1.1.5"
    ])
    func trustedReleasePage(htmlURL: String) async throws {
        let outcome = try await checkForUpdates(htmlURL: htmlURL)

        #expect(outcome == .updateAvailable(
            currentVersion: "1.1.4",
            latestVersion: "1.1.5",
            releasePage: try #require(URL(string: htmlURL))
        ))
    }

    @Test("Update check rejects release pages outside this repository", arguments: [
        // Scheme
        "http://github.com/ciretose-code/Eyeballs/releases/tag/v1.1.5",
        "javascript:alert(1)",
        "file:///ciretose-code/Eyeballs/releases/tag/v1.1.5",
        "//github.com/ciretose-code/Eyeballs/releases/tag/v1.1.5",
        "/ciretose-code/Eyeballs/releases/tag/v1.1.5",
        // Host
        "https://evil.com/ciretose-code/Eyeballs/releases/tag/v1.1.5",
        "https://github.com.evil.com/ciretose-code/Eyeballs/releases/tag/v1.1.5",
        "https://evilgithub.com/ciretose-code/Eyeballs/releases/tag/v1.1.5",
        "https://gist.github.com/ciretose-code/Eyeballs/releases/tag/v1.1.5",
        "https://github.com./ciretose-code/Eyeballs/releases/tag/v1.1.5",
        "https:///ciretose-code/Eyeballs/releases/tag/v1.1.5",
        // User info and port
        "https://github.com@evil.com/ciretose-code/Eyeballs/releases/tag/v1.1.5",
        "https://github.com:443@evil.com/ciretose-code/Eyeballs/releases/tag/v1.1.5",
        "https://user@github.com/ciretose-code/Eyeballs/releases/tag/v1.1.5",
        "https://user:password@github.com/ciretose-code/Eyeballs/releases/tag/v1.1.5",
        "https://github.com:8443/ciretose-code/Eyeballs/releases/tag/v1.1.5",
        // Path
        "https://github.com",
        "https://github.com/ciretose-code/Eyeballs",
        "https://github.com/ciretose-code/Eyeballs-evil/releases/tag/v1.1.5",
        "https://github.com/evil/Eyeballs/releases/tag/v1.1.5",
        "https://github.com/evil/ciretose-code/Eyeballs/releases/tag/v1.1.5",
        "https://github.com//ciretose-code/Eyeballs/releases/tag/v1.1.5",
        "https://github.com/evil?/ciretose-code/Eyeballs/",
        "https://github.com/evil#/ciretose-code/Eyeballs/",
        "https://github.com/ciretose-code/Eyeballs/../../evil/repo",
        "https://github.com/ciretose-code/Eyeballs/./releases",
        "https://github.com/ciretose-code/Eyeballs/..",
        "https://github.com/ciretose-code/Eyeballs/%2e%2e/%2E%2E/evil/repo",
        "https://github.com/ciretose-code/Eyeballs/..%2f..%2fevil/repo",
        "https://github.com/ciretose-code/Eyeballs/%252e%252e/%252e%252e/evil/repo",
        #"https://github.com/ciretose-code/Eyeballs/..\..\evil/repo"#
    ])
    func untrustedReleasePage(htmlURL: String) async {
        await #expect(throws: ReleaseCheckError.invalidResponse) {
            try await checkForUpdates(htmlURL: htmlURL)
        }
    }

    private func checkForUpdates(htmlURL: String) async throws -> ReleaseCheckOutcome {
        let currentVersion = try #require(AppReleaseVersion(shortVersion: "1.1", buildVersion: "4"))
        let json = try JSONEncoder().encode(["tag_name": "v1.1.5", "html_url": htmlURL])
        let checker = try GitHubReleaseChecker(
            currentVersion: currentVersion,
            fetcher: MockReleaseFetcher(json: String(decoding: json, as: UTF8.self))
        )

        return try await checker.checkForUpdates()
    }

    @Test("Update check sends an uncached request to the GitHub releases API")
    func releaseRequest() async throws {
        let currentVersion = try #require(AppReleaseVersion(shortVersion: "1.1", buildVersion: "5"))
        let fetcher = MockReleaseFetcher(json: """
        {
          "tag_name": "v1.1.5",
          "html_url": "https://github.com/ciretose-code/Eyeballs/releases/tag/v1.1.5"
        }
        """)

        _ = try await GitHubReleaseChecker(currentVersion: currentVersion, fetcher: fetcher).checkForUpdates()

        let request = try #require(fetcher.lastRequest)
        #expect(request.url?.absoluteString == "https://api.github.com/repos/ciretose-code/Eyeballs/releases/latest")
        #expect(request.cachePolicy == .reloadIgnoringLocalCacheData)
        #expect(request.value(forHTTPHeaderField: "Accept") == "application/vnd.github+json")
        #expect(request.value(forHTTPHeaderField: "User-Agent") == "Eyeballs/1.1.5")
    }

    @Test("Update checks share a dedicated session with short timeouts and no disk cache")
    func dedicatedSession() throws {
        let currentVersion = try #require(AppReleaseVersion(shortVersion: "1.1", buildVersion: "5"))
        let session = GitHubReleaseChecker.session

        #expect(session !== URLSession.shared)
        #expect(session.configuration.timeoutIntervalForRequest == 15)
        #expect(session.configuration.timeoutIntervalForResource == 30)
        #expect((session.configuration.urlCache?.diskCapacity ?? 0) == 0)
        #expect(try GitHubReleaseChecker(currentVersion: currentVersion).fetcher as? URLSession === session)
        #expect(try GitHubReleaseChecker(bundle: .main).fetcher as? URLSession === session)
    }

    @Test("Release checker reports an invalid releases URL as such")
    func invalidReleasesURL() throws {
        let currentVersion = try #require(AppReleaseVersion(shortVersion: "1.1", buildVersion: "5"))

        #expect(throws: URLError(.badURL)) {
            try GitHubReleaseChecker(currentVersion: currentVersion, releasesURL: nil)
        }
    }

    @Test("Automatic checks are enabled by default and respect a stored preference")
    func automaticChecksDefault() throws {
        let suiteName = "ReleaseCheckScheduleTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        #expect(ReleaseCheckSchedule.automaticChecksEnabled(using: defaults))

        defaults.set(false, forKey: ReleaseCheckSchedule.automaticChecksEnabledKey)
        #expect(!ReleaseCheckSchedule.automaticChecksEnabled(using: defaults))
    }

    @Test("Automatic check is due when never checked or a day has passed")
    func checkDue() {
        let now = Date(timeIntervalSinceReferenceDate: 1_000_000)

        #expect(ReleaseCheckSchedule.isCheckDue(lastCheck: nil, now: now))
        #expect(!ReleaseCheckSchedule.isCheckDue(lastCheck: now.addingTimeInterval(-60 * 60), now: now))
        #expect(ReleaseCheckSchedule.isCheckDue(lastCheck: now.addingTimeInterval(-24 * 60 * 60), now: now))
        #expect(ReleaseCheckSchedule.isCheckDue(lastCheck: now.addingTimeInterval(60 * 60), now: now))
    }

    @Test("Skipped version suppresses automatic notification only for that version")
    func skippedVersion() {
        #expect(ReleaseCheckSchedule.shouldNotify(latestVersion: "1.1.9", skippedVersion: nil))
        #expect(!ReleaseCheckSchedule.shouldNotify(latestVersion: "1.1.9", skippedVersion: "1.1.9"))
        #expect(ReleaseCheckSchedule.shouldNotify(latestVersion: "1.1.10", skippedVersion: "1.1.9"))
    }
}

private final class MockReleaseFetcher: ReleaseFetching {
    private let data: Data
    private let response: URLResponse
    private(set) var lastRequest: URLRequest?

    init(json: String, statusCode: Int = 200) {
        self.data = Data(json.utf8)
        self.response = HTTPURLResponse(
            url: URL(string: "https://api.github.com/repos/ciretose-code/Eyeballs/releases/latest")!,
            statusCode: statusCode,
            httpVersion: nil,
            headerFields: nil
        )!
    }

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        lastRequest = request
        return (data, response)
    }
}
