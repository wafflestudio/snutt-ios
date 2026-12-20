//
//  ThemeAPIRepository.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import APIClientInterface
import Dependencies
import ThemesInterface

public struct ThemeAPIRepository: ThemeRepository {
    @Dependency(\.apiClient) private var apiClient

    public init() {}

    public func fetchThemes() async throws -> [Theme] {
        // The server lists themes from the oldest. Show the user's newest themes first, after the built-in ones.
        let themes = try await apiClient.getThemes().ok.body.json
        let builtInThemes = themes.filter { $0.kind == .BUILTIN }
        let userThemes = themes.filter { $0.kind != .BUILTIN }.sorted { $0.id > $1.id }
        return (builtInThemes + userThemes).map { $0.toTheme() }
    }

    public func updateTheme(theme: Theme) async throws -> Theme {
        let themes = try await apiClient.modifyTheme(
            path: .init(themeId: theme.id.rawValue),
            body: .json(.init(colors: theme.colorPayloads, name: theme.name))
        ).ok.body.json
        return try require(themes.first { $0.id == theme.id.rawValue }).toTheme()
    }

    public func createTheme(theme: Theme) async throws -> Theme {
        let themes = try await apiClient.addTheme(
            body: .json(.init(colors: theme.colorPayloads, name: theme.name))
        ).ok.body.json
        return try require(themes.newestCustomTheme).toTheme()
    }

    public func deleteTheme(themeId: ThemeID) async throws {
        _ = try await apiClient.deleteTheme(path: .init(themeId: themeId.rawValue)).ok
    }

    public func copyTheme(themeId: ThemeID) async throws -> Theme {
        let themes = try await apiClient.copyTheme(path: .init(themeId: themeId.rawValue)).ok.body.json
        return try require(themes.newestCustomTheme).toTheme()
    }
}

extension [Components.Schemas.ThemeResponse] {
    /// The server returns every theme after a change, and numbers new themes in increasing order.
    fileprivate var newestCustomTheme: Element? {
        filter { $0.kind == .CUSTOM }.max { $0.id < $1.id }
    }
}

extension Theme {
    fileprivate var colorPayloads: [Components.Schemas.ColorSet] {
        colors.map { .init(backgroundColor: $0.bgHex, foregroundColor: $0.fgHex) }
    }
}

extension Components.Schemas.ThemeResponse {
    fileprivate func toTheme() -> Theme {
        let status: Theme.Status =
            switch kind {
            case .BUILTIN: .builtIn
            case .DOWNLOADED: .customDownloaded
            case .CUSTOM: publication == nil ? .customPrivate : .customPublished
            }
        return Theme(
            id: ThemeID(rawValue: id),
            name: name,
            colors: colors.map { LectureColor(fgHex: $0.foregroundColor, bgHex: $0.backgroundColor) },
            status: status
        )
    }
}
