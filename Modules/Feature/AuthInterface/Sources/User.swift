import APIClientInterface
import Foundation
import Tagged

public struct User: Sendable, Codable, Hashable {
    public let id: UserID
    /// `nil` if the user signs in only with social accounts.
    public let localID: Username?
    public let email: String?
    public let nickname: Nickname

    public init(
        id: UserID,
        localID: Username?,
        email: String?,
        nickname: Nickname
    ) {
        self.id = id
        self.localID = localID
        self.email = email
        self.nickname = nickname
    }

    public init(dto: Components.Schemas.UserResponse) {
        self.init(
            id: UserID(rawValue: dto.id),
            localID: dto.localId.map(Username.init(rawValue:)),
            email: dto.email,
            nickname: .init(nickname: dto.nickname, tag: dto.nicknameTag)
        )
    }
}

public struct Nickname: Sendable, Codable, Hashable, CustomStringConvertible {
    public let nickname: String
    public let tag: String

    public init(nickname: String, tag: String) {
        self.nickname = nickname
        self.tag = tag
    }

    public var description: String {
        "\(nickname)#\(tag)"
    }
}
