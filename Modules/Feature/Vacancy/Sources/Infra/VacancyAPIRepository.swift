//
//  VacancyAPIRepository.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import APIClientInterface
import Dependencies
import Foundation
import FoundationUtility
import TimetableInterface
import VacancyInterface

public struct VacancyAPIRepository: VacancyRepository {
    @Dependency(\.apiClient) private var apiClient

    public init() {}

    public func fetchVacancyLectures() async throws -> [Lecture] {
        try await apiClient.getVacancyNotificationLectures().ok.body.json.lectures.map { $0.toLecture() }
    }

    public func addVacancyLecture(lectureID: LectureID) async throws {
        _ = try await apiClient.addVacancyNotification(path: .init(lectureId: lectureID.rawValue)).ok
    }

    public func deleteVacancyLecture(lectureID: LectureID) async throws {
        _ = try await apiClient.deleteVacancyNotification(path: .init(lectureId: lectureID.rawValue)).ok
    }

    public func isVacancyNotificationEnabled(lectureID: LectureID) async throws -> Bool {
        try await apiClient.existsVacancyNotification(path: .init(lectureId: lectureID.rawValue)).ok.body
            .json
    }
}

extension Components.Schemas.VacancyNotificationLectureResponse {
    /// The vacancy list shows the lecture's title, instructor, credit and registration, so the times are left out.
    fileprivate func toLecture() -> Lecture {
        Lecture(
            id: LectureID(rawValue: id),
            timetableLectureID: nil,
            courseTitle: courseTitle,
            timePlaces: [],
            lectureNumber: lectureNumber,
            instructor: instructor,
            credit: Int64(credit),
            courseNumber: courseNumber,
            department: nil,
            academicYear: nil,
            remark: nil,
            evLecture: courseId.map { EvLecture(evLectureID: Int($0), avgRating: nil, evaluationCount: nil) },
            colorIndex: 0,
            customColor: .temporary,
            classification: nil,
            category: nil,
            wasFull: wasFull,
            registrationCount: registrationCount,
            quota: quota,
            freshmenQuota: nil
        )
    }
}
