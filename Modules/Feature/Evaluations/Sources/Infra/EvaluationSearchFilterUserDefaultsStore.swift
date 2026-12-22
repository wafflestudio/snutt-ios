//
//  EvaluationSearchFilterUserDefaultsStore.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import Dependencies
import DependenciesUtility
import Foundation
import SharedAppMetadata

struct EvaluationSearchFilterUserDefaultsStore: EvaluationSearchFilterStore {
    @Dependency(\.userDefaults) private var userDefaults

    @Dependency(\.appMetadata) private var appMetadata

    /// Filters hold names in the app's language, which match nothing once the language changes.
    private var key: String {
        "evaluationSearchFilterTags.\(appMetadata[.language])"
    }

    func loadTags() -> [SearchTag] {
        guard let data = userDefaults.data(forKey: key),
            let tags = try? JSONDecoder().decode([SearchTag].self, from: data)
        else { return [] }
        return tags
    }

    func saveTags(_ tags: [SearchTag]) {
        guard let data = try? JSONEncoder().encode(tags) else { return }
        userDefaults.set(data, forKey: key)
    }
}
