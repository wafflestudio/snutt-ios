//
//  DiaryID.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

#if FEATURE_LECTURE_DIARY
import Tagged

public enum DiaryIDTag {}

/// 제출한 강의 일기장 식별 ID
public typealias DiaryID = Tagged<DiaryIDTag, String>

public enum DiaryQuestionIDTag {}

/// 강의 일기장 질문 식별 ID
public typealias DiaryQuestionID = Tagged<DiaryQuestionIDTag, String>
#endif
