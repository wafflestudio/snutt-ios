#if FEATURE_LECTURE_DIARY
//
//  LectureDiaryWriteRoute.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import LectureDiaryInterface
import Tagged
import TimetableInterface

public struct LectureDiaryWriteRoute: Sendable, Identifiable {
    public let target: DiaryTargetLecture
    public let referrer: DiaryWriteReferrer

    /// Keyed by lecture so a repeated request for the lecture already open does not replace its write screen.
    public var id: LectureID { target.lectureID }

    public init(target: DiaryTargetLecture, referrer: DiaryWriteReferrer) {
        self.target = target
        self.referrer = referrer
    }
}
#endif
