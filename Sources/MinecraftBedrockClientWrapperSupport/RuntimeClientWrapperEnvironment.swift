import Foundation

public enum RuntimeClientWrapperEnvironment {
    public static let executableKey = "MCPELAUNCHER_CLIENT_EXECUTABLE"
    public static let workingDirectoryKey = "MCPELAUNCHER_CLIENT_WORKING_DIRECTORY"
    public static let outputLogKey = "MCPELAUNCHER_CLIENT_OUTPUT_LOG"
    public static let googleCredentialFileKey = "MCPELAUNCHER_GOOGLE_CREDENTIAL_FILE"
    public static let credentialDirectoryPrefix = "mcpelauncher-credential-"

    public static func removeCredentialFile(atPath path: String?) {
        guard let path, !path.isEmpty else {
            return
        }
        let fileURL = URL(fileURLWithPath: path, isDirectory: false)
        let directoryURL = fileURL.deletingLastPathComponent()
        let isOwnFolder = directoryURL.lastPathComponent.hasPrefix(credentialDirectoryPrefix)
        try? FileManager.default.removeItem(at: isOwnFolder ? directoryURL : fileURL)
    }

    public static func isNoisyImageDecodeLine(_ line: String) -> Bool {
        line.contains("NO LOG FILE! - Image failed to load from memory")
            && line.contains("Reason: unknown image type")
    }
}
