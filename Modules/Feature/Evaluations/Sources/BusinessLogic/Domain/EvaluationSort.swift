//
//  EvaluationSort.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

/// An ordering of an evaluation list.
enum EvaluationSort: String, CaseIterable, Hashable, Identifiable, Sendable {
    case recommended
    case latest

    var id: Self { self }
}
