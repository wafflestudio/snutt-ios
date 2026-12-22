//
//  MyEvaluationsViewModel.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import AnalyticsInterface
import Dependencies
import Foundation
import Observation
import SwiftUtility
import TimetableInterface

@MainActor
@Observable
final class MyEvaluationsViewModel {
    /// The user's evaluations written in one semester.
    struct Section: Equatable, Identifiable {
        let quarter: Quarter
        let items: [EvaluationWithLecture]
        /// Whether `items` holds the whole semester, which is only known once the last page is loaded.
        let isComplete: Bool

        var id: Quarter { quarter }
    }

    private(set) var evaluationsState: LoadState<PagedContent<EvaluationWithLecture>> = .loading
    /// Whether the user wrote an evaluation after the list was loaded, which only a reload can bring in.
    private(set) var isMissingNewEvaluation = false

    @ObservationIgnored
    @Dependency(\.evaluationRepository) private var repository

    @ObservationIgnored
    @Dependency(\.analyticsLogger) private var analyticsLogger

    @ObservationIgnored
    @Dependency(\.notificationCenter) private var notificationCenter

    @ObservationIgnored
    private let likeToggle = EvaluationLikeToggle()

    @ObservationIgnored
    private let pageLoader = EvaluationPageLoader()

    /// Counts the changes applied to the screen, to notice one made while a request was in flight.
    @ObservationIgnored
    private var changeCount = 0

    init() {
        Task.scoped(
            to: self,
            subscribing: notificationCenter.messages(of: EvaluationChangedMessage.self)
        ) { @MainActor viewModel, message in
            guard message.sender != ObjectIdentifier(viewModel) else { return }
            viewModel.apply(message.change)
        }
    }

    /// Sections by semester, most recent first.
    ///
    /// The server returns evaluations in the order they were written, which need not follow their semesters:
    /// an evaluation written late for an old semester comes first. Each section keeps that order within itself.
    var sections: [Section]? {
        guard case .loaded(let content) = evaluationsState else { return nil }
        return Dictionary(grouping: content.items, by: \.evaluation.quarter)
            .map { Section(quarter: $0.key, items: $0.value, isComplete: content.nextCursor == nil) }
            .sorted { $0.quarter > $1.quarter }
    }

    func load() async throws {
        if evaluationsState.isFailed { evaluationsState = .loading }
        let wasMissingNewEvaluation = isMissingNewEvaluation
        isMissingNewEvaluation = false
        do {
            let page = try await fetchUnchanged(
                since: { changeCount },
                fetch: {
                    try await repository.fetchMyEvaluations(cursor: nil)
                }
            )
            evaluationsState = .loaded(PagedContent(page))
        } catch {
            if wasMissingNewEvaluation { isMissingNewEvaluation = true }
            evaluationsState = evaluationsState.afterFailedLoad()
            throw error
        }
    }

    func loadMoreIfNeeded(after item: EvaluationWithLecture) async {
        guard case .loaded(let content) = evaluationsState else { return }
        let loaded = await pageLoader.nextPage(after: item.id, of: content) { cursor in
            try await repository.fetchMyEvaluations(cursor: cursor)
        }
        guard let loaded,
            case .loaded(let currentContent) = evaluationsState,
            currentContent.nextCursor == loaded.cursor
        else { return }
        evaluationsState = .loaded(currentContent.appending(loaded.page))
    }

    func toggleLike(_ evaluation: LectureEvaluation) async throws {
        try await likeToggle.toggle(evaluation, from: self) { like in
            apply(.liked(evaluation.id, like))
        }
    }

    func deleteEvaluation(_ id: EvaluationID) async throws {
        try await repository.deleteEvaluation(id: id)
        apply(.deleted(id))
        notificationCenter.post(.deleted(id), from: self)
        analyticsLogger.logEvent(AnalyticsAction.deleteReview(evaluationID: id))
    }

    func reportEvaluation(_ id: EvaluationID, reason: String) async throws {
        try await repository.reportEvaluation(id: id, reason: reason)
        analyticsLogger.logEvent(AnalyticsAction.reportReview(evaluationID: id))
    }

    private func apply(_ change: EvaluationChange) {
        if case .created = change {
            isMissingNewEvaluation = true
            return
        }
        changeCount += 1
        guard case .loaded(var content) = evaluationsState else { return }
        content.replace(change.evaluationID, with: change.applied)
        evaluationsState = .loaded(content)
    }
}
