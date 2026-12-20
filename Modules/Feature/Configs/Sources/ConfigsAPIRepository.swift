import APIClientInterface
import ConfigsInterface
import Dependencies
import Foundation

public struct ConfigsAPIRepository: ConfigsRepository {
    @Dependency(\.apiClient) private var apiClient

    public init() {}

    public func fetchConfigs() async throws -> ConfigsModel {
        let configs = try await apiClient.getConfigs().ok.body.json.additionalProperties
        let jsonData = try JSONEncoder().encode(configs)
        return try JSONDecoder().decode(ConfigsModel.self, from: jsonData)
    }
}
