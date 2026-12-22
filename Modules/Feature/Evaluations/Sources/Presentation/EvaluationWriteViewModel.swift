//
//  EvaluationWriteViewModel.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import AnalyticsInterface
import Dependencies
import Foundation
import Observation
import TimetableInterface

@MainActor
@Observable
final class EvaluationWriteViewModel {
    enum SubmissionState: Equatable {
        case editing
        case submitting
    }

    let lectureID: EvaluationLectureID
    /// The evaluation being edited, or `nil` when writing a new one.
    let editedEvaluation: LectureEvaluation?
    /// The semester a new evaluation starts on, when the user is known to have taken the lecture then.
    private let takenQuarter: Quarter?
    private(set) var targetState: LoadState<EvaluationWriteTarget> = .loading
    private(set) var submissionState: SubmissionState = .editing
    // The form's fields are observed one by one, so typing the review updates only the views that read it.
    /// The picked semester. `nil` while a new evaluation has none, or when an edited one stays in a semester
    /// the server no longer offers.
    var semesterLectureID: SemesterLectureID?
    var rating: Double?
    var scores: [EvaluationCriterion: Double]
    var content: String
    /// The form as it was first filled in, to tell whether the user changed anything.
    private var initialDraft: EvaluationDraft

    @ObservationIgnored
    @Dependency(\.evaluationRepository) private var repository

    @ObservationIgnored
    @Dependency(\.analyticsLogger) private var analyticsLogger

    @ObservationIgnored
    @Dependency(\.notificationCenter) private var notificationCenter

    init(
        lectureID: EvaluationLectureID,
        takenQuarter: Quarter? = nil,
        editing evaluation: LectureEvaluation? = nil
    ) {
        self.lectureID = lectureID
        self.takenQuarter = takenQuarter
        editedEvaluation = evaluation
        let draft = evaluation.map(EvaluationDraft.init(editing:)) ?? EvaluationDraft()
        semesterLectureID = draft.semesterLectureID
        rating = draft.rating
        scores = draft.scores
        content = draft.content
        initialDraft = draft
    }

    var draft: EvaluationDraft {
        var draft = EvaluationDraft()
        draft.semesterLectureID = semesterLectureID
        draft.rating = rating
        draft.scores = scores
        draft.content = content
        return draft
    }

    var canSubmit: Bool {
        submissionState == .editing && draft.submission != nil && hasUnsavedChanges
            && (editedEvaluation != nil || semesterLectureID != nil)
    }

    var hasUnsavedChanges: Bool {
        draft != initialDraft
    }

    /// A semester can be picked unless it already has the user's evaluation, other than the one being edited.
    func isSelectable(_ semesterLecture: SemesterLecture) -> Bool {
        !semesterLecture.hasMyEvaluation || semesterLecture.id == initialDraft.semesterLectureID
    }

    /// The edited evaluation's semester when `target` doesn't offer it, which happens after the lecture
    /// was cancelled or handed to another instructor.
    func unofferedQuarter(in target: EvaluationWriteTarget) -> Quarter? {
        guard let quarter = editedEvaluation?.quarter,
            !target.semesterLectures.contains(where: { $0.quarter == quarter })
        else { return nil }
        return quarter
    }

    func load() async throws {
        if targetState.isFailed { targetState = .loading }
        let target: EvaluationWriteTarget
        do {
            target = try await repository.fetchWriteTarget(lectureID: lectureID)
        } catch {
            targetState = targetState.afterFailedLoad()
            throw error
        }
        if semesterLectureID == nil {
            let semesterLecture =
                if let editedEvaluation {
                    target.semesterLectures.first { $0.quarter == editedEvaluation.quarter }
                } else {
                    // The lecture may be offered again after the semester the user took it in.
                    target.semesterLectures.first { $0.quarter == takenQuarter && isSelectable($0) }
                        ?? target.semesterLectures.first(where: isSelectable)
                }
            semesterLectureID = semesterLecture?.id
            initialDraft.semesterLectureID = semesterLecture?.id
        }
        targetState = .loaded(target)
    }

    func submit() async throws -> EvaluationID? {
        guard canSubmit, let submission = draft.submission else { return nil }
        submissionState = .submitting
        defer { submissionState = .editing }
        if let editedEvaluation {
            let evaluation = try await repository.updateEvaluation(
                id: editedEvaluation.id,
                submission,
                movingTo: semesterLectureID == initialDraft.semesterLectureID ? nil : semesterLectureID
            )
            notificationCenter.post(.edited(evaluation), from: self)
            analyticsLogger.logEvent(AnalyticsAction.editReview(evaluationID: editedEvaluation.id))
            return editedEvaluation.id
        }
        guard let semesterLectureID else { return nil }
        let evaluationID = try await repository.createEvaluation(submission, for: semesterLectureID)
        notificationCenter.post(.created(evaluationID, lectureID: lectureID), from: self)
        analyticsLogger.logEvent(AnalyticsAction.writeReview(lectureID: lectureID))
        return evaluationID
    }
}
