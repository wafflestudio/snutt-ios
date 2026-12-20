//
//  TimetableAPIRepository.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import APIClientInterface
import AuthInterface
import Dependencies
import Foundation
import FoundationUtility
import Tagged
import ThemesInterface
import TimetableInterface

public struct TimetableAPIRepository: TimetableRepository {
    @Dependency(\.apiClient) private var apiClient
    @Dependency(\.authState) private var authState

    public init() {}

    public func fetchTimetable(timetableID: TimetableID) async throws -> Timetable {
        try await apiClient.getTimetable(path: .init(timetableId: timetableID.rawValue)).ok.body.json
            .toTimetable(userID: currentUserID)
    }

    public func fetchRecentTimetable() async throws -> Timetable {
        try await apiClient.getMostRecentlyUpdatedTimetable().ok.body.json.toTimetable(userID: currentUserID)
    }

    public func fetchTimetableMetadataList() async throws -> [TimetableMetadata] {
        try await apiClient.getTimetableBriefs().ok.body.json.toTimetableMetadataList()
    }

    public func updateTimetableTitle(timetableID: TimetableID, title: String) async throws -> [TimetableMetadata] {
        try await apiClient.modifyTimetable(
            path: .init(timetableId: timetableID.rawValue),
            body: .json(.init(title: title))
        ).ok.body.json.toTimetableMetadataList()
    }

    public func updateTimetableTheme(timetableID: TimetableID, theme: Theme) async throws -> Timetable {
        try await apiClient.modifyTimetableTheme(
            path: .init(timetableId: timetableID.rawValue),
            body: .json(.init(themeId: theme.id.rawValue))
        ).ok.body.json.toTimetable(userID: currentUserID)
    }

    public func setPrimaryTimetable(timetableID: TimetableID) async throws {
        _ = try await apiClient.setPrimary(path: .init(timetableId: timetableID.rawValue)).ok
    }

    public func unsetPrimaryTimetable(timetableID: TimetableID) async throws {
        _ = try await apiClient.unsetPrimary(path: .init(timetableId: timetableID.rawValue)).ok
    }

    public func copyTimetable(timetableID: TimetableID) async throws -> [TimetableMetadata] {
        try await apiClient.copyTimetable(path: .init(timetableId: timetableID.rawValue)).ok.body.json
            .toTimetableMetadataList()
    }

    public func deleteTimetable(timetableID: TimetableID) async throws -> [TimetableMetadata] {
        try await apiClient.deleteTimetable(path: .init(timetableId: timetableID.rawValue)).ok.body.json
            .toTimetableMetadataList()
    }

    public func addLecture(
        timetableID: TimetableID,
        lectureID: LectureID,
        overrideOnConflict: Bool = false
    ) async throws -> Timetable {
        try await apiClient.addLecture(
            path: .init(timetableId: timetableID.rawValue),
            body: .json(.init(isForced: overrideOnConflict, lectureId: lectureID.rawValue))
        ).ok.body.json.toTimetable(userID: currentUserID)
    }

    public func removeLecture(timetableID: TimetableID, lectureID: TimetableLectureID) async throws -> Timetable {
        try await apiClient.deleteLecture(
            path: .init(
                timetableId: timetableID.rawValue,
                timetableLectureId: lectureID.rawValue
            )
        ).ok.body.json.toTimetable(userID: currentUserID)
    }

    public func createTimetable(title: String, quarter: Quarter) async throws -> [TimetableMetadata] {
        try await apiClient.addTimetable(
            body: .json(
                .init(
                    semester: require(.init(rawValue: quarter.semester.rawValue)),
                    title: title,
                    year: Int32(quarter.year)
                )
            )
        ).ok.body.json.toTimetableMetadataList()
    }

    /// Timetable responses don't name their owner, and this repository only reads the user's own timetables.
    private var currentUserID: UserID? {
        authState.userID
    }
}

extension [Components.Schemas.TimetableBriefResponse] {
    /// From the oldest timetable to the newest. The server doesn't guarantee an order.
    fileprivate func toTimetableMetadataList() throws -> [TimetableMetadata] {
        try sorted { $0.id < $1.id }.map { try $0.toTimetableMetadata() }
    }
}

extension Components.Schemas.TimetableBriefResponse {
    fileprivate func toTimetableMetadata() throws -> TimetableMetadata {
        try TimetableMetadata(
            id: TimetableID(rawValue: id),
            title: title,
            quarter: Quarter(year: Int(year), semester: require(Semester(rawValue: semester.rawValue))),
            totalCredit: Int(totalCredit),
            isPrimary: isPrimary
        )
    }
}
