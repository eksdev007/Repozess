import Foundation
import ReposesRepositoryModel

func makeRepositoryFixture() throws -> URL {
    let rootURL = FileManager.default.temporaryDirectory
        .appending(path: UUID().uuidString, directoryHint: .isDirectory)

    try FileManager.default.createDirectory(at: rootURL, withIntermediateDirectories: true)
    try FileManager.default.createDirectory(
        at: rootURL.appending(path: ".git", directoryHint: .isDirectory),
        withIntermediateDirectories: true
    )
    return rootURL
}

func createFile(rootURL: URL, relativePath: String, content: String) throws -> URL {
    let fileURL = rootURL.appending(path: relativePath)
    try FileManager.default.createDirectory(
        at: fileURL.deletingLastPathComponent(),
        withIntermediateDirectories: true
    )
    FileManager.default.createFile(
        atPath: fileURL.path,
        contents: Data(content.utf8)
    )
    return fileURL.standardizedFileURL
}

func makeEntity(
    id: String,
    kind: CodeEntityKind,
    name: String,
    displayName: String,
    parentID: String?,
    fileURL: URL,
    relativePath: String,
    roles: Set<CodeEntityRole> = []
) -> CodeEntity {
    CodeEntity(
        id: id,
        kind: kind,
        name: name,
        displayName: displayName,
        parentID: parentID,
        fileURL: fileURL,
        relativePath: relativePath,
        location: nil,
        roles: roles,
        annotations: [],
        signature: nil,
        evidence: []
    )
}
