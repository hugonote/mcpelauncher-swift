import Darwin
import Foundation

extension FileManager {
    func isSymbolicLink(at url: URL) -> Bool {
        (try? attributesOfItem(atPath: url.path)[.type] as? FileAttributeType) == .typeSymbolicLink
    }

    func removeItemIfPresent(at url: URL) throws {
        if fileExists(atPath: url.path) || isSymbolicLink(at: url) {
            try removeItem(at: url)
        }
    }

    func subdirectories(of url: URL) -> [URL] {
        let contents = (try? contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        )) ?? []
        return contents.filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
    }

    func isMinecraftWorld(at url: URL) -> Bool {
        fileExists(atPath: url.appendingPathComponent("level.dat", isDirectory: false).path)
    }

    func minecraftWorldName(at url: URL) -> String {
        let nameURL = url.appendingPathComponent("levelname.txt", isDirectory: false)
        let name = (try? String(contentsOf: nameURL, encoding: .utf8))?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return name.isEmpty ? url.lastPathComponent : name
    }

    func installStagedDirectory(_ staged: URL, at destination: URL) throws {
        if !fileExists(atPath: destination.path) {
            try moveItem(at: staged, to: destination)
            return
        }
        guard renamex_np(staged.path, destination.path, UInt32(RENAME_SWAP)) == 0 else {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
    }

    public func replaceDirectory(at url: URL) throws {
        try removeItemIfPresent(at: url)
        try createDirectory(at: url, withIntermediateDirectories: true)
    }

    func copyItemReplacingExisting(from sourceURL: URL, to destinationURL: URL) throws {
        try removeItemIfPresent(at: destinationURL)
        try createDirectory(
            at: destinationURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try copyItem(at: sourceURL, to: destinationURL)
    }

    func copyContentsOfDirectory(at sourceURL: URL, to destinationURL: URL) throws {
        try createDirectory(at: destinationURL, withIntermediateDirectories: true)
        for item in try contentsOfDirectory(at: sourceURL, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) {
            try copyItemReplacingExisting(
                from: item,
                to: destinationURL.appendingPathComponent(item.lastPathComponent, isDirectory: item.hasDirectoryPath)
            )
        }
    }
}

extension Decodable {
    static func readJSON(at url: URL) -> Self? {
        (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode(Self.self, from: $0) }
    }
}

extension Encodable {
    func writeJSON(to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(self).write(to: url, options: [.atomic])
    }
}
