//
//  LegacyTimetableTests.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import Foundation
import Testing
import ThemesInterface
import TimetableInterface
import TimetableUIComponents

@Suite
struct LegacyTimetableTests {
    @Test("v2 API 이전에 저장한 시간표를 읽는다")
    func decode() throws {
        let timetable = try decode(theme: #"{"customTheme":{"themeID":"66adac5e70971558fad95900"}}"#)
        #expect(timetable.title == "나의 시간표")
        #expect(timetable.quarter == Quarter(year: 2026, semester: .second))
        #expect(timetable.isPrimary)
        #expect(timetable.theme == .customTheme(themeID: -1))
        #expect(timetable.lectures.map(\.courseTitle) == ["자료구조", "논리설계"])
        #expect(timetable.lectures.map(\.id) == [-1, -2])
        #expect(timetable.lectures.first?.customColor == LectureColor(fgHex: "#ffffff", bgHex: "#B82E31"))
        #expect(timetable.lectures.first?.timePlaces.first?.place == "301-101")
    }

    @Test("내장 테마의 색상을 유지한다")
    func builtInTheme() throws {
        let timetable = try decode(
            theme: ##"""
                {"builtInTheme":{"_0":{
                  "id":"fall","name":"fall","status":{"builtIn":{}},
                  "colors":[{"fgHex":"#ffffff","bgHex":"#B82E31"}]
                }}}
                """##
        )
        let colors = [LectureColor(fgHex: "#ffffff", bgHex: "#B82E31")]
        #expect(timetable.theme == .builtInTheme(Theme(id: -1, name: "fall", colors: colors, status: .builtIn)))
    }

    @Test("현재 형식은 예전 형식으로 읽지 않아도 된다")
    func currentFormat() throws {
        let timetable = PreviewHelpers.preview(id: 1)
        let decoded = try JSONDecoder().decode(Timetable.self, from: JSONEncoder().encode(timetable))
        #expect(decoded.id == timetable.id)
        #expect(decoded.lectures == timetable.lectures)
    }

    private func decode(theme: String) throws -> Timetable {
        let json = """
            {
              "id": "66adac5e70971558fad958ff",
              "title": "나의 시간표",
              "quarter": {"year": 2026, "semester": 3},
              "userID": "5f000000000000000000000a",
              "isPrimary": true,
              "theme": \(theme),
              "lectures": [
                \(lecture(id: "6682b60e92e3ec084f94cfe2", title: "자료구조")),
                \(lecture(id: "6682b60e92e3ec084f94cfe3", title: "논리설계"))
              ]
            }
            """
        return try JSONDecoder().decode(LegacyTimetable.self, from: Data(json.utf8)).toTimetable()
    }

    private func lecture(id: String, title: String) -> String {
        """
        {
          "id": "\(id)",
          "timetableLectureID": "a\(id.dropFirst())",
          "courseTitle": "\(title)",
          "timePlaces": [{
            "id": "0-9-0-301-101-false",
            "day": 0,
            "startTime": {"hour": 9, "minute": 0},
            "endTime": {"hour": 10, "minute": 15},
            "place": "301-101",
            "isCustom": false
          }],
          "credit": 3,
          "colorIndex": 0,
          "customColor": {"fgHex": "#ffffff", "bgHex": "#B82E31"},
          "wasFull": false,
          "registrationCount": 0
        }
        """
    }
}
