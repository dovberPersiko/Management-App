import DedicationsDomain
import Foundation

/// Keeps content in one JSON file for each application, so that it is there at the next launch.
public actor FileDedicationsCache: DedicationsCache {
    /// Part of the file name. Raise it when the Kit learns to read content that it used to leave
    /// out, so that an updated app downloads everything again.
    private static let version = 1

    private let directory: URL

    /// Creates a cache in `directory`, which is made when first needed.
    public init(directory: URL) {
        self.directory = directory
    }

    /// The stored content. Throws `DedicationsCacheError` for a file that cannot be used.
    public func cachedContent(applicationId: ApplicationID) throws -> PublishedContent? {
        let file = file(for: applicationId)
        guard FileManager.default.fileExists(atPath: file.path) else {
            return nil
        }
        let data: Data
        do {
            data = try Data(contentsOf: file)
        } catch {
            throw DedicationsCacheError.readFailed(reason: error.localizedDescription)
        }
        do {
            return try JSONDecoder().decode(PublishedContent.self, from: data)
        } catch {
            throw DedicationsCacheError.corruptedData
        }
    }

    /// Replaces the file in one step, so that it is never half written.
    public func store(_ content: PublishedContent, applicationId: ApplicationID) throws {
        do {
            try FileManager.default.createDirectory(
                at: directory, withIntermediateDirectories: true)
            try JSONEncoder().encode(content)
                .write(to: file(for: applicationId), options: .atomic)
        } catch {
            throw DedicationsCacheError.writeFailed(reason: error.localizedDescription)
        }
    }

    /// Deletes the file.
    public func removeContent(applicationId: ApplicationID) throws {
        let file = file(for: applicationId)
        guard FileManager.default.fileExists(atPath: file.path) else {
            return
        }
        do {
            try FileManager.default.removeItem(at: file)
        } catch {
            throw DedicationsCacheError.writeFailed(reason: error.localizedDescription)
        }
    }

    private func file(for applicationId: ApplicationID) -> URL {
        directory.appending(path: "\(applicationId.value).v\(Self.version).json")
    }
}
