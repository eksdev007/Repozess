import Foundation
import Testing
@testable import AppLauncher

@Suite("App Launcher Support")
struct AppLauncherSupportTests {
    @Test
    func derivesLauncherPathsFromWorkspaceLayout() {
        let sourceFileURL = URL(fileURLWithPath: "/tmp/Reposes/Sources/Launcher/main.swift")
        let launcherBinaryURL = URL(fileURLWithPath: "/tmp/Reposes/.build/debug/app")

        let paths = AppLauncherPaths.resolve(
            sourceFileURL: sourceFileURL,
            launcherBinaryURL: launcherBinaryURL,
            configuration: "release"
        )

        #expect(paths.repoRoot.path == "/tmp/Reposes")
        #expect(paths.scriptURL.path == "/tmp/Reposes/Scripts/reposes")
        #expect(paths.xcodeBuiltBinaryURL.path == "/tmp/Reposes/.build/debug/Reposes")
        #expect(paths.bundleBinaryURL.path == "/tmp/Reposes/.build/release/Repozess.app/Contents/MacOS/Repozess")
    }
}
