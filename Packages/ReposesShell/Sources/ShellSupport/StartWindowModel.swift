import Foundation

package struct StartWindowModel {
    private enum BundleInfoKey: String {
        case displayName = "CFBundleDisplayName"
        case name = "CFBundleName"
        case shortVersion = "CFBundleShortVersionString"
        case buildVersion = "CFBundleVersion"
    }

    package let appName: String
    package let versionLabel: String
    package let recentProjectURLs: [URL]

    package static func make(recentWorkspaces: [RecentWorkspace], bundle: Bundle = .main) -> StartWindowModel {
        StartWindowModel(
            appName: appName(from: bundle),
            versionLabel: versionLabel(from: bundle),
            recentProjectURLs: recentWorkspaces.map(\.url)
        )
    }

    private static func appName(from bundle: Bundle) -> String {
        if let displayName = infoValue(for: .displayName, in: bundle),
           displayName.isEmpty == false {
            return displayName
        }

        if let name = infoValue(for: .name, in: bundle),
           name.isEmpty == false {
            return name
        }

        return AppBrand.displayName
    }

    private static func versionLabel(from bundle: Bundle) -> String {
        let shortVersion = infoValue(for: .shortVersion, in: bundle)
        let buildVersion = infoValue(for: .buildVersion, in: bundle)

        switch (shortVersion, buildVersion) {
        case let (.some(short), .some(build)):
            return "Version \(short) (\(build))"
        case let (.some(short), .none):
            return "Version \(short)"
        case let (.none, .some(build)):
            return "Build \(build)"
        case (.none, .none):
            return "Beta"
        }
    }

    private static func infoValue(for key: BundleInfoKey, in bundle: Bundle) -> String? {
        bundle.infoDictionary?[key.rawValue] as? String
    }
}
