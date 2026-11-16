import Foundation
import os

enum Configuration: String, CaseIterable {
    case dev
    case prod

    var specs: [OpenAPISpec] {
        [mainSpec, evSpec]
    }

    private var mainSpec: OpenAPISpec {
        let remoteURL: URL = {
            switch self {
            case .dev:
                URL(string: "https://snutt-api-dev.wafflestudio.com/v3/api-docs")!
            case .prod:
                URL(string: "https://snutt-api.wafflestudio.com/v3/api-docs")!
            }
        }()
        let jsonFileName: String = {
            switch self {
            case .dev:
                "openapi-dev.json"
            case .prod:
                "openapi-prod.json"
            }
        }()
        return OpenAPISpec(kind: .main, remoteURL: remoteURL, jsonFileName: jsonFileName)
    }

    /// EV endpoints are served by the main server under `/v1/ev-service/v1` and documented in its `v1compat` group.
    /// Production has not moved to the new server yet, so both configurations read the dev spec.
    private var evSpec: OpenAPISpec {
        let remoteURL = URL(string: "https://snutt-api-dev.wafflestudio.com/v3/api-docs/v1compat")!
        let jsonFileName: String = {
            switch self {
            case .dev:
                "openapi-ev-dev.json"
            case .prod:
                "openapi-ev-prod.json"
            }
        }()
        return OpenAPISpec(kind: .ev, remoteURL: remoteURL, jsonFileName: jsonFileName)
    }
}

enum OpenAPISpecKind: String {
    case main
    case ev
}

struct OpenAPISpec: Sendable {
    let kind: OpenAPISpecKind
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

    private func downloadOpenAPISpec(for configuration: Configuration, spec: OpenAPISpec) async throws {
        let fileURL = openAPISpecPath(for: spec)
        let specURL = spec.remoteURL
        let rawData: Data
        if fileManager.fileExists(atPath: fileURL.path) {
            print(
                "🔄 OpenAPI spec [\(spec.kind.rawValue)] for \(configuration.rawValue) already exists. "
                    + "Revalidating..."
            )
            rawData = try Data(contentsOf: fileURL)
        } else {
            try fileManager.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let (downloadedData, _) = try await URLSession.shared.data(from: specURL)
            rawData = downloadedData
        }
        let specString = String(data: rawData, encoding: .utf8)?
            .replacingOccurrences(of: "\"400 (1)\"", with: "\"400\"")
            .replacingOccurrences(of: "\"400 (2)\"", with: "\"402\"")
        guard let specString else { throw DownloadError("Failed to process OpenAPI spec") }
        guard let processedData = specString.data(using: .utf8)
        else { throw DownloadError("Failed to convert OpenAPI spec to data") }
        let jsonObject =
            try JSONSerialization.jsonObject(with: processedData, options: []) as! [String: Any]
        let validatedJsonObject = validated(jsonObject: jsonObject, specKind: spec.kind)
        let prettyPrintedData = try JSONSerialization.data(
            withJSONObject: validatedJsonObject,
            options: [.prettyPrinted, .withoutEscapingSlashes, .sortedKeys]
        )
        try prettyPrintedData.write(to: fileURL, options: .atomic)
        print("✅ OpenAPI spec [\(spec.kind.rawValue)] for \(configuration.rawValue) downloaded successfully.")
    }

    private func validated(jsonObject: [String: Any], specKind: OpenAPISpecKind) -> [String: Any] {
        var validatedObject = jsonObject
        switch specKind {
        case .main:
            validatedObject.updateValueRecursively(
                keyPath: "paths./v1/configs.get.responses.200.content.application/json.schema",
                value: ["type": "object", "additionalProperties": true]
            )
        case .ev:
            validatedObject.keepOnlyEvServicePaths()
            validatedObject.removeClientHeaderParametersRecursively()
            validatedObject.removeUnreferencedSchemas()
        }
        validatedObject.transformJsonEnumTypesRecursively()
        return validatedObject
    }

    private func downloadAll() async throws {
        let configurations: [Configuration] = [.dev, .prod]
        print("🚀 Starting OpenAPI spec download process...")
        try await withThrowingTaskGroup(of: Void.self) { group in
            for configuration in configurations {
                for spec in configuration.specs {
                    group.addTask {
                        try await downloadOpenAPISpec(for: configuration, spec: spec)
                    }
                }
            }
            try await group.waitForAll()
        }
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

        print("🚀 Downloading OpenAPI specs for \(configuration.rawValue)...")
        for spec in configuration.specs {
            try await downloadOpenAPISpec(for: configuration, spec: spec)
        }
    }

    func main() {
        print("")
        let args = CommandLine.arguments
        let semaphore = DispatchSemaphore(value: 0)

        Task {
            do {
                if args.count > 1 {
                    let configName = args[1]
                    try await downloadConfiguration(configName)
                } else {
                    print("❌ Configuration is required")
                    print("Usage: swift \(args[0]) [dev|prod]")
                }
            } catch {
                print("❌ Error downloading OpenAPI spec: \(error)")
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
    /// The `v1compat` group documents every legacy endpoint. Keep only the EV ones and drop their
    /// `/v1/ev-service` prefix, which the client's server URL already carries.
    mutating func keepOnlyEvServicePaths() {
        let servicePrefix = "/v1/ev-service"
        guard let paths = self["paths"] as? [String: Any] else { return }
        self["paths"] = Dictionary(
            uniqueKeysWithValues: paths.compactMap { path, item in
                path.hasPrefix(servicePrefix + "/v1/") ? (String(path.dropFirst(servicePrefix.count)), item) : nil
            }
        )
        removeValue(forKey: "servers")
    }

    /// Client info headers (`x-os-type`, `x-app-version`, …) are sent by `AuthenticationMiddleware` on every request.
    mutating func removeClientHeaderParametersRecursively() {
        for key in keys {
            if var nestedDict = self[key] as? [String: Any] {
                nestedDict.removeClientHeaderParametersRecursively()
                self[key] = nestedDict
            }
        }
        guard let parameters = self["parameters"] as? [[String: Any]] else { return }
        let remaining = parameters.filter { parameter in
            !(parameter["in"] as? String == "header" && (parameter["name"] as? String)?.hasPrefix("x-") == true)
        }
        if remaining.isEmpty {
            removeValue(forKey: "parameters")
        } else {
            self["parameters"] = remaining
        }
    }

    /// Drops schemas that no remaining path reaches, so only EV types are generated.
    mutating func removeUnreferencedSchemas() {
        guard var components = self["components"] as? [String: Any],
            let schemas = components["schemas"] as? [String: Any]
        else { return }
        let schemaPrefix = "#/components/schemas/"
        var reachable = Set<String>()
        var pending = Self.schemaReferences(in: self["paths"] as Any, prefix: schemaPrefix)
        while let name = pending.popLast() {
            guard reachable.insert(name).inserted, let schema = schemas[name] else { continue }
            pending.append(contentsOf: Self.schemaReferences(in: schema, prefix: schemaPrefix))
        }
        components["schemas"] = schemas.filter { reachable.contains($0.key) }
        self["components"] = components
    }

    private static func schemaReferences(in value: Any, prefix: String) -> [String] {
        if let dictionary = value as? [String: Any] {
            var references = dictionary.values.flatMap { schemaReferences(in: $0, prefix: prefix) }
            if let reference = dictionary["$ref"] as? String, reference.hasPrefix(prefix) {
                references.append(String(reference.dropFirst(prefix.count)))
            }
            return references
        }
        if let array = value as? [Any] {
            return array.flatMap { schemaReferences(in: $0, prefix: prefix) }
        }
        return []
    }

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
