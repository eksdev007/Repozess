import Foundation

struct AppLauncherPaths {
    let repoRoot: URL
    let scriptURL: URL
    let xcodeBuiltBinaryURL: URL
    let bundleBinaryURL: URL

    static func resolve(
        sourceFileURL: URL,
        launcherBinaryURL: URL,
        configuration: String,
        scriptRelativePath: String = "Scripts/reposes",
        appBundleName: String = "Repozess.app",
        bundledBinaryName: String = "Repozess",
        xcodeBuiltBinaryName: String = "Reposes"
    ) -> AppLauncherPaths {
        let repoRoot = sourceFileURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .standardizedFileURL

        return AppLauncherPaths(
            repoRoot: repoRoot,
            scriptURL: repoRoot.appending(path: scriptRelativePath),
            xcodeBuiltBinaryURL: launcherBinaryURL
                .deletingLastPathComponent()
                .appendingPathComponent(xcodeBuiltBinaryName)
                .standardizedFileURL,
            bundleBinaryURL: repoRoot
                .appendingPathComponent(".build")
                .appendingPathComponent(configuration)
                .appendingPathComponent(appBundleName)
                .appendingPathComponent("Contents/MacOS/\(bundledBinaryName)")
                .standardizedFileURL
        )
    }
}
