import Foundation
import Testing
@testable import ReposesShellSupport

private typealias PropertyListDictionary = [String: PropertyListValue]

@Suite("Start Window Model")
struct StartWindowModelTests {
    @Test
    func makePrefersDisplayNameAndFormatsCombinedVersionLabel() throws {
        let bundle = try makeBundle(info: [
            "CFBundleDisplayName": "Repozess Studio",
            "CFBundleName": "Repozess",
            "CFBundleShortVersionString": "1.4.0",
            "CFBundleVersion": "83"
        ])
        let recentURL = URL(fileURLWithPath: "/tmp/repozess")

        let model = StartWindowModel.make(
            recentWorkspaces: [RecentWorkspace(url: recentURL)],
            bundle: bundle
        )

        #expect(model.appName == "Repozess Studio")
        #expect(model.versionLabel == "Version 1.4.0 (83)")
        #expect(model.recentProjectURLs == [recentURL])
    }

    @Test
    func makeFallsBackToBundleNameAndHandlesBuildOnlyVersion() throws {
        let bundle = try makeBundle(info: [
            "CFBundleName": "Repozess Internal",
            "CFBundleVersion": "104"
        ])

        let model = StartWindowModel.make(recentWorkspaces: [], bundle: bundle)

        #expect(model.appName == "Repozess Internal")
        #expect(model.versionLabel == "Build 104")
        #expect(model.recentProjectURLs.isEmpty)
    }

    @Test
    func makeFallsBackToBrandAndBetaWhenBundleMetadataIsMissing() throws {
        let bundle = try makeBundle(info: [:])

        let model = StartWindowModel.make(recentWorkspaces: [], bundle: bundle)

        #expect(model.appName == AppBrand.displayName)
        #expect(model.versionLabel == "Beta")
    }

    private func makeBundle(info: PropertyListDictionary) throws -> Bundle {
        let root = FileManager.default.temporaryDirectory
            .appending(path: "RepozessStartWindowTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        let bundleURL = root.appending(path: "Fixtures.bundle", directoryHint: .isDirectory)
        let contentsURL = bundleURL.appending(path: "Contents", directoryHint: .isDirectory)

        try FileManager.default.createDirectory(at: contentsURL, withIntermediateDirectories: true)
        let plist = contentsURL.appending(path: "Info.plist")
        let data = try PropertyListSerialization.data(
            fromPropertyList: info.rawValue,
            format: .xml,
            options: 0
        )
        try data.write(to: plist)

        return try #require(Bundle(url: bundleURL))
    }
}

private enum PropertyListValue {
    case string(String)

    var rawValue: String {
        switch self {
        case let .string(value):
            value
        }
    }
}

extension PropertyListValue: ExpressibleByStringLiteral {
    init(stringLiteral value: String) {
        self = .string(value)
    }
}

private extension Dictionary where Key == String, Value == PropertyListValue {
    var rawValue: [String: String] {
        mapValues(\.rawValue)
    }
}
