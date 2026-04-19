import Foundation
import ReposesRepositoryModel

public final class RepositoryIndexStore: @unchecked Sendable {
    public static let shared = RepositoryIndexStore()
    private static let cacheDirectoryName = "Reposes"

    private let cacheDirectory: URL
    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()
    private let fileManager = FileManager.default
    private let lock = NSLock()
    private var entries: [RepositoryIndexManifest: RepositoryIndex] = [:]
    private var inFlightBuilds: [RepositoryIndexManifest: DispatchGroup] = [:]

    public init(cacheDirectory: URL? = nil) {
        if let cacheDirectory {
            self.cacheDirectory = cacheDirectory.standardizedFileURL
        } else {
            let baseURL = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            self.cacheDirectory = baseURL
                .appending(path: Self.cacheDirectoryName, directoryHint: .isDirectory)
                .appending(path: "RepositoryIndexCache", directoryHint: .isDirectory)
                .standardizedFileURL
        }

        do {
            try FileManager.default.createDirectory(
                at: self.cacheDirectory,
                withIntermediateDirectories: true
            )
        } catch {
            Self.reportCacheFailure("create cache directory", url: self.cacheDirectory, error: error)
        }
    }

    public func index(for scope: RepositoryScope, build: () throws -> RepositoryIndex) throws -> RepositoryIndex {
        while true {
            lock.lock()
            if let cachedIndex = entries[scope.manifest] {
                lock.unlock()
                return cachedIndex
            }

            if let cachedIndex = loadFromDisk(for: scope.manifest) {
                entries[scope.manifest] = cachedIndex
                lock.unlock()
                return cachedIndex
            }

            if let inFlightBuild = inFlightBuilds[scope.manifest] {
                lock.unlock()
                inFlightBuild.wait()
                continue
            }

            let buildGroup = DispatchGroup()
            buildGroup.enter()
            inFlightBuilds[scope.manifest] = buildGroup
            lock.unlock()

            do {
                let index = try build()

                lock.lock()
                let committedIndex: RepositoryIndex
                if let existing = entries[scope.manifest] {
                    committedIndex = existing
                } else {
                    entries[scope.manifest] = index
                    committedIndex = index
                }
                inFlightBuilds[scope.manifest] = nil
                lock.unlock()

                buildGroup.leave()
                if committedIndex.manifest == index.manifest {
                    persist(committedIndex)
                }
                return committedIndex
            } catch {
                lock.lock()
                inFlightBuilds[scope.manifest] = nil
                lock.unlock()
                buildGroup.leave()
                throw error
            }
        }
    }

    public func cachedIndex(for manifest: RepositoryIndexManifest) -> RepositoryIndex? {
        lock.lock()
        if let cachedIndex = entries[manifest] {
            lock.unlock()
            return cachedIndex
        }
        lock.unlock()

        guard let cachedIndex = loadFromDisk(for: manifest) else {
            return nil
        }

        lock.lock()
        if entries[manifest] == nil {
            entries[manifest] = cachedIndex
        }
        lock.unlock()
        return cachedIndex
    }

    public func refreshIndex(
        for scope: RepositoryScope,
        build: () throws -> RepositoryIndex
    ) throws -> RepositoryIndex {
        let index = try build()

        lock.lock()
        entries[scope.manifest] = index
        lock.unlock()

        persist(index)
        return index
    }

    public func prewarmFromDisk(for manifest: RepositoryIndexManifest) {
        lock.lock()
        if entries[manifest] != nil {
            lock.unlock()
            return
        }
        lock.unlock()

        guard let cachedIndex = loadFromDisk(for: manifest) else {
            return
        }

        lock.lock()
        if entries[manifest] == nil {
            entries[manifest] = cachedIndex
        }
        lock.unlock()
    }

    public func clear() {
        lock.lock()
        defer { lock.unlock() }

        entries.removeAll()
        inFlightBuilds.removeAll()
        do {
            if fileManager.fileExists(atPath: cacheDirectory.path) {
                try fileManager.removeItem(at: cacheDirectory)
            }
            try fileManager.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
        } catch {
            Self.reportCacheFailure("clear cache directory", url: cacheDirectory, error: error)
        }
    }

    private func loadFromDisk(for manifest: RepositoryIndexManifest) -> RepositoryIndex? {
        let fileURL = cacheFileURL(for: manifest.rootURL)
        guard fileManager.fileExists(atPath: fileURL.path) else {
            return nil
        }

        do {
            let data = try Data(contentsOf: fileURL)
            let index = try decoder.decode(RepositoryIndex.self, from: data)
            guard index.manifest == manifest else {
                return nil
            }
            return index
        } catch {
            Self.reportCacheFailure("load cached index", url: fileURL, error: error)
            return nil
        }
    }

    private func persist(_ index: RepositoryIndex) {
        let fileURL = cacheFileURL(for: index.manifest.rootURL)

        do {
            let data = try encoder.encode(index)
            try fileManager.createDirectory(
                at: cacheDirectory,
                withIntermediateDirectories: true
            )
            try data.write(to: fileURL, options: .atomic)
        } catch {
            Self.reportCacheFailure("persist cached index", url: fileURL, error: error)
        }
    }

    private func cacheFileURL(for rootURL: URL) -> URL {
        cacheDirectory
            .appending(path: stableIdentifier(for: rootURL), directoryHint: .notDirectory)
            .appendingPathExtension("json")
    }

    private func stableIdentifier(for url: URL) -> String {
        var hash: UInt64 = 1_469_598_103_934_665_603

        for byte in url.standardizedFileURL.path.utf8 {
            hash ^= UInt64(byte)
            hash &*= 1_099_511_628_211
        }

        return String(hash, radix: 16)
    }

    private static func reportCacheFailure(_ operation: String, url: URL, error: Error) {
        let message = "Reposes repository index cache failed to \(operation) at \(url.path): \(error)\n"
        FileHandle.standardError.write(Data(message.utf8))
    }
}
