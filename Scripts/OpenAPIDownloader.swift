import Foundation

enum Configuration: String {
    case dev
    case prod

    var spec: OpenAPISpec {
        switch self {
        case .dev:
            OpenAPISpec(
                remoteURL: URL(string: "https://snutt-api-dev.wafflestudio.com/v3/api-docs")!,
                jsonFileName: "openapi-dev.json"
            )
        case .prod:
            OpenAPISpec(
                remoteURL: URL(string: "https://snutt-api.wafflestudio.com/v3/api-docs")!,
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
        // Two `400` responses of one operation are documented as separate keys, which aren't valid status codes.
        let specString = String(decoding: rawData, as: UTF8.self)
            .replacingOccurrences(of: "\"400 (1)\"", with: "\"400\"")
            .replacingOccurrences(of: "\"400 (2)\"", with: "\"402\"")
        guard let jsonObject = try JSONSerialization.jsonObject(with: Data(specString.utf8)) as? [String: Any] else {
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
        validatedObject.updateValueRecursively(
            keyPath: "paths./v1/configs.get.responses.200.content.application/json.schema",
            value: ["type": "object", "additionalProperties": true]
        )
        validatedObject.transformJsonEnumTypesRecursively()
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

extension Dictionary where Key == String, Value == Any {
    mutating func transformJsonEnumTypesRecursively() {
        for key in keys {
            if var nestedDict = self[key] as? [String: Any] {
                nestedDict.transformJsonEnumTypesRecursively()
                self[key] = nestedDict
            }
        }
        if let typeValue = self["type"] as? String, typeValue == "string",
            let enumValue = self["enum"] as? [Any]
        {
            let conversionResult = canConvertAllStringElementsToInt(enumValue)
            if conversionResult.canConvert, let intArray = conversionResult.intArray {
                self["enum"] = intArray
                self["type"] = "integer"
            }
        }
    }

    mutating func updateValueRecursively(keyPath: String, value: Any) {
        let keys = keyPath.split(separator: ".").map(String.init).filter { !$0.isEmpty }
        guard !keys.isEmpty else {
            return
        }
        updateValueRecursiveHelper(at: keys, value: value)
    }

    private mutating func updateValueRecursiveHelper(at keys: [String], value: Any) {
        guard let firstKey = keys.first else {
            return
        }
        let remainingKeys = Array(keys.dropFirst())
        if remainingKeys.isEmpty {
            self[firstKey] = value
        } else {
            var nestedDict: [String: Any]
            if let existingValue = self[firstKey], let dict = existingValue as? [String: Any] {
                nestedDict = dict
            } else {
                nestedDict = [String: Any]()
            }
            nestedDict.updateValueRecursiveHelper(at: remainingKeys, value: value)
            self[firstKey] = nestedDict
        }
    }
}

private func canConvertAllStringElementsToInt(
    _ array: [Any]
) -> (
    canConvert: Bool, intArray: [Int]?
) {
    let intArray = array.compactMap { $0 as? String }.compactMap { Int($0) }
    return (intArray.count == array.count, intArray)
}

OpenAPIDownloader().main()
