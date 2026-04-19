import CryptoKit
import Foundation

public enum RepositoryIndexFingerprint {
    public static func make(
        rootURL: URL,
        swiftFiles: [URL]
    ) -> String {
        let standardizedRootURL = rootURL.standardizedFileURL
        let standardizedRootPath = standardizedRootURL.path
        var lines = [standardizedRootPath]
        lines.reserveCapacity(swiftFiles.count + 1)

        for fileURL in swiftFiles.sorted(by: { lhs, rhs in
            lhs.standardizedFileURL.path.localizedStandardCompare(rhs.standardizedFileURL.path) == .orderedAscending
        }) {
            let standardizedURL = fileURL.standardizedFileURL
            let relativePath: String
            if standardizedURL.path.hasPrefix(standardizedRootPath) {
                relativePath = String(standardizedURL.path.dropFirst(standardizedRootPath.count))
                    .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            } else {
                relativePath = standardizedURL.lastPathComponent
            }
            let fileSize: Int
            let modifiedAt: TimeInterval
            do {
                let values = try standardizedURL.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
                fileSize = values.fileSize ?? 0
                modifiedAt = values.contentModificationDate?.timeIntervalSince1970 ?? 0
            } catch {
                fileSize = 0
                modifiedAt = 0
                reportFingerprintFailure(url: standardizedURL, error: error)
            }
            lines.append("\(relativePath)\u{1F}|\u{1F}\(fileSize)\u{1F}|\u{1F}\(modifiedAt)")
        }

        let manifest = lines.joined(separator: "\n")
        let digest = SHA256.hash(data: Data(manifest.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private static func reportFingerprintFailure(url: URL, error: Error) {
        let message = "Reposes repository fingerprint could not read metadata for \(url.path): \(error)\n"
        FileHandle.standardError.write(Data(message.utf8))
    }
}
