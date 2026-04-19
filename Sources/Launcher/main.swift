import Foundation
import Darwin

enum AppLauncherError: Error {
    case failedToLaunch(Int32)
    case missingBundleBinary(URL)
    case failedToExec(Int32)
}

let arguments = Array(CommandLine.arguments.dropFirst())

if arguments.contains("--help") || arguments.contains("-h") {
    print(
        """
        Usage: swift run app [debug|release]

        Builds the Repozess .app bundle and opens it with Launch Services.
        """
    )
    exit(0)
}

let configuration = arguments.first ?? "debug"

guard ["debug", "release"].contains(configuration), arguments.count <= 1 else {
    fputs("Usage: swift run app [debug|release]\n", stderr)
    exit(1)
}

let launcherBinaryURL = URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL
let paths = AppLauncherPaths.resolve(
    sourceFileURL: URL(fileURLWithPath: #filePath),
    launcherBinaryURL: launcherBinaryURL,
    configuration: configuration
)

guard FileManager.default.isReadableFile(atPath: paths.scriptURL.path) else {
    fputs("Missing launcher script at \(paths.scriptURL.path)\n", stderr)
    exit(1)
}

do {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/bin/bash")
    process.arguments = [paths.scriptURL.path, "bundle", configuration]
    if FileManager.default.isExecutableFile(atPath: paths.xcodeBuiltBinaryURL.path) {
        process.arguments?.append(contentsOf: ["--source-binary", paths.xcodeBuiltBinaryURL.path])
    }
    process.currentDirectoryURL = paths.repoRoot
    process.standardInput = FileHandle.standardInput
    process.standardOutput = FileHandle.standardOutput
    process.standardError = FileHandle.standardError

    try process.run()
    process.waitUntilExit()

    guard process.terminationStatus == 0 else {
        throw AppLauncherError.failedToLaunch(process.terminationStatus)
    }

    guard FileManager.default.isExecutableFile(atPath: paths.bundleBinaryURL.path) else {
        throw AppLauncherError.missingBundleBinary(paths.bundleBinaryURL)
    }

    FileManager.default.changeCurrentDirectoryPath(paths.repoRoot.path)

    var argv = [strdup(paths.bundleBinaryURL.path), nil]
    defer {
        free(argv[0])
    }

    try argv.withUnsafeMutableBufferPointer { buffer in
        guard let baseAddress = buffer.baseAddress else {
            throw AppLauncherError.failedToExec(EINVAL)
        }

        execv(paths.bundleBinaryURL.path, baseAddress)
        throw AppLauncherError.failedToExec(errno)
    }
} catch AppLauncherError.failedToLaunch(let status) {
    fputs("Launcher exited with status \(status)\n", stderr)
    exit(status)
} catch AppLauncherError.missingBundleBinary(let url) {
    fputs("Missing app bundle binary at \(url.path)\n", stderr)
    exit(1)
} catch AppLauncherError.failedToExec(let errorCode) {
    fputs("Failed to exec app bundle: \(String(cString: strerror(errorCode)))\n", stderr)
    exit(1)
} catch {
    fputs("Failed to run app launcher: \(error)\n", stderr)
    exit(1)
}
