//
//  EvaluationSearchFilterStore.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

/// Persists the lecture search filters so they survive app launches.
protocol EvaluationSearchFilterStore: Sendable {
    func loadTags() -> [SearchTag]
    func saveTags(_ tags: [SearchTag])
}
