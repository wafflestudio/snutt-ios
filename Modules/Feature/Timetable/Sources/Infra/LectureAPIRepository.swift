//
//  LectureAPIRepository.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import APIClientInterface
import AuthInterface
import Dependencies
import Foundation
import TimetableInterface

public struct LectureAPIRepository: LectureRepository {
    @Dependency(\.apiClient) private var apiClient
    @Dependency(\.authState) private var authState

    public init() {}

    public func fetchBuildingList(places: [LectureBuilding]) async throws -> [Building] {
        let joinedPlaces = places.joined(separator: ",")
        let response = try await apiClient.searchBuildings(query: .init(places: joinedPlaces)).ok.body.json
        return response.compactMap { Building(dto: $0) }
    }

    public func updateLecture(
        timetableID: TimetableID,
        lecture: Lecture,
        colorChanged: Bool,
        overrideOnConflict: Bool
    ) async throws -> Timetable {
        guard let lectureID = lecture.timetableLectureID else {
            throw LocalizedErrorCode.lectureNotFound
        }
        let color = colorChanged ? lecture.colorSelection : (paletteIndex: nil, customColor: nil)
        let requestDto = try Components.Schemas.TimetableLectureModifyRequest(
            academicYear: lecture.academicYear,
            category: lecture.category,
            categoryPre2025: lecture.categoryPre2025,
            classification: lecture.classification,
            classPlaceAndTimes: lecture.timePlaces.toDTO(),
            courseTitle: lecture.courseTitle,
            credit: lecture.credit.map(Int32.init(clamping:)),
            customColor: color.customColor,
            instructor: lecture.instructor,
            isForced: overrideOnConflict,
            paletteIndex: color.paletteIndex,
            remark: lecture.remark,
            resetFields: []
        )
        return try await apiClient.modifyLecture(
            path: .init(timetableId: timetableID.rawValue, timetableLectureId: lectureID.rawValue),
            body: .json(requestDto)
        ).ok.body.json.toTimetable(userID: currentUserID)
    }

    public func addCustomLecture(
        timetableID: TimetableID,
        lecture: Lecture,
        overrideOnConflict: Bool
    ) async throws -> Timetable {
        let color = lecture.colorSelection
        let requestDto = try Components.Schemas.CustomTimetableLectureAddRequest(
            classPlaceAndTimes: lecture.timePlaces.toDTO(),
            courseTitle: lecture.courseTitle,
            credit: lecture.credit.map(Int32.init(clamping:)),
            customColor: color.customColor,
            instructor: lecture.instructor,
            isForced: overrideOnConflict,
            paletteIndex: color.paletteIndex,
            remark: lecture.remark
        )
        return try await apiClient.addCustomLecture(
            path: .init(timetableId: timetableID.rawValue),
            body: .json(requestDto)
        ).ok.body.json.toTimetable(userID: currentUserID)
    }

    public func resetLecture(timetableID: TimetableID, lectureID: TimetableLectureID) async throws -> Timetable {
        try await apiClient.resetLecture(
            path: .init(timetableId: timetableID.rawValue, timetableLectureId: lectureID.rawValue),
            body: .json(.init(isForced: false))
        ).ok.body.json.toTimetable(userID: currentUserID)
    }

    public func addBookmark(lectureID: LectureID) async throws {
        _ = try await apiClient.addBookmarkLecture(path: .init(lectureId: lectureID.rawValue)).ok
    }

    public func removeBookmark(lectureID: LectureID) async throws {
        _ = try await apiClient.deleteBookmarkLecture(path: .init(lectureId: lectureID.rawValue)).ok
    }

    public func isBookmarked(lectureID: LectureID) async throws -> Bool {
        try await apiClient.existsBookmarkLecture(path: .init(lectureId: lectureID.rawValue)).ok.body.json
    }

    public func fetchBookmarks(quarter: Quarter) async throws -> [Lecture] {
        let response = try await apiClient.getBookmarks(
            query: .init(
                year: Int32(quarter.year),
                semester: require(.init(rawValue: quarter.semester.rawValue))
            )
        ).ok.body.json
        return try response.lectures.map { try $0.toLecture() }
    }

    private var currentUserID: UserID? {
        authState.userID
    }
}

extension Lecture {
    /// The server takes either a 0-based index into the theme's colors or a custom color.
    fileprivate var colorSelection: (paletteIndex: Int32?, customColor: Components.Schemas.ColorSet?) {
        if colorIndex > 0 {
            (Int32(colorIndex - 1), nil)
        } else {
            (nil, customColor?.dto)
        }
    }
}

extension Building {
    init?(dto: Components.Schemas.BuildingResponse) {
        guard let location = dto.location else { return nil }
        self.init(
            id: String(dto.id),
            number: dto.buildingNumber,
            nameKor: dto.buildingNameKor,
            nameEng: dto.buildingNameEng,
            location: Location(latitude: location.latitude, longitude: location.longitude),
            campus: .init(rawValue: dto.campus.rawValue) ?? .GWANAK
        )
    }
}
