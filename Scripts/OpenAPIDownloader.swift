import Foundation

enum Configuration: String {
    case dev
    case prod

    /// The app talks to the `v2` API only. The server also documents a `v1compat` group for older app versions.
    var spec: OpenAPISpec {
        switch self {
        case .dev:
            OpenAPISpec(
                remoteURL: URL(string: "https://snutt-api-dev.wafflestudio.com/v3/api-docs/v2")!,
                jsonFileName: "openapi-dev.json"
            )
        case .prod:
            OpenAPISpec(
                remoteURL: URL(string: "https://snutt-api.wafflestudio.com/v3/api-docs/v2")!,
                jsonFileName: "openapi-prod.json"
            )
        }
    }
}

struct OpenAPISpec: Sendable {
    let remoteURL: URL
    let jsonFileName: String
}

struct OpenAPIDownloader: Sendable {
    private var fileManager: FileManager {
        FileManager.default
    }

    private func openAPISpecPath(for spec: OpenAPISpec) -> URL {
        URL(filePath: fileManager.currentDirectoryPath)
            .appending(path: "OpenAPI")
            .appending(path: spec.jsonFileName, directoryHint: .notDirectory)
    }

    /// Downloads a spec that isn't in the repository yet. A spec that is already there is the source of truth
    /// for code generation and is left untouched: delete the file to fetch the server's current spec.
    private func downloadOpenAPISpec(for configuration: Configuration, spec: OpenAPISpec) async throws {
        let fileURL = openAPISpecPath(for: spec)
        let label = "for \(configuration.rawValue)"
        guard !fileManager.fileExists(atPath: fileURL.path) else {
            print("📄 OpenAPI spec \(label) already exists. Delete \(fileURL.lastPathComponent) to download it again.")
            return
        }
        try fileManager.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let (rawData, response) = try await URLSession.shared.data(from: spec.remoteURL)
        guard let statusCode = (response as? HTTPURLResponse)?.statusCode, statusCode == 200 else {
            throw DownloadError("\(spec.remoteURL) did not return a spec: \(response)")
        }
        guard let jsonObject = try JSONSerialization.jsonObject(with: rawData) as? [String: Any] else {
            throw DownloadError("\(spec.remoteURL) did not return a JSON object")
        }
        let validatedJsonObject = validated(jsonObject: jsonObject)
        guard let paths = validatedJsonObject["paths"] as? [String: Any], !paths.isEmpty else {
            throw DownloadError("OpenAPI spec \(label) has no paths")
        }
        let prettyPrintedData = try JSONSerialization.data(
            withJSONObject: validatedJsonObject,
            options: [.prettyPrinted, .withoutEscapingSlashes, .sortedKeys]
        )
        try prettyPrintedData.write(to: fileURL, options: .atomic)
        print("✅ OpenAPI spec \(label) downloaded successfully.")
    }

    private func validated(jsonObject: [String: Any]) -> [String: Any] {
        var validatedObject = jsonObject
        // The client's server URL comes from the app's configuration.
        validatedObject.removeValue(forKey: "servers")
        return validatedObject
    }

    func downloadConfiguration(_ configName: String) async throws {
        let configuration: Configuration
        switch configName.lowercased() {
        case "dev":
            configuration = .dev
        case "prod":
            configuration = .prod
        default:
            throw DownloadError("Unknown configuration: \(configName)")
        }

        print("🚀 Downloading OpenAPI spec for \(configuration.rawValue)...")
        try await downloadOpenAPISpec(for: configuration, spec: configuration.spec)
    }

    func main() {
        print("")
        let args = CommandLine.arguments
        guard args.count > 1 else {
            print("❌ Configuration is required")
            print("Usage: swift \(args[0]) [dev|prod]")
            exit(1)
        }
        let semaphore = DispatchSemaphore(value: 0)
        Task {
            do {
                try await downloadConfiguration(args[1])
            } catch {
                print("❌ Error downloading OpenAPI spec: \(error)")
                exit(1)
            }
            semaphore.signal()
        }
        semaphore.wait()
    }

    private struct DownloadError: Error, LocalizedError {
        let message: String
        init(_ message: String) {
            self.message = message
        }
    }
}

OpenAPIDownloader().main()
