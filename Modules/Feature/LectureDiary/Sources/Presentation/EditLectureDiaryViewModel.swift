#if FEATURE_LECTURE_DIARY
//
//  EditLectureDiaryViewModel.swift
//  SNUTT
//
//  Copyright © 2025 wafflestudio.com. All rights reserved.
//

import AnalyticsInterface
import Dependencies
import Foundation
import LectureDiaryInterface
import Observation
import TimetableInterface

@Observable
@MainActor
public final class EditLectureDiaryViewModel {
    @ObservationIgnored
    @Dependency(\.lectureDiaryRepository) private var repository

    @ObservationIgnored
    @Dependency(\.analyticsLogger) private var analyticsLogger

    private(set) var questionnaireState: QuestionnaireState = .loading
    var classTypes: [AnswerOption] = []
    var selectedClassTypes: ClassTypeSelection = .init()
    private(set) var selectedAnswers: [DiaryQuestionID: Int] = [:]  // questionID -> answerIndex
    var extraComment: String = ""

    let target: DiaryTargetLecture
    let referrer: DiaryWriteReferrer

    private(set) var progress: WriteProgress = .selectingActivity

    var nextLecture: NextLecture? = nil

    var isSubmitting: Bool {
        if case .submitting = progress { true } else { false }
    }

    var canSubmit: Bool {
        progress == .answeringQuestions && !selectedClassTypes.selected.isEmpty && allQuestionsAnswered
    }

    private var allQuestionsAnswered: Bool {
        guard case .loaded(let questions) = questionnaireState else {
            return false
        }
        return questions.allSatisfy { selectedAnswers[$0.id] != nil }
    }

    public init(target: DiaryTargetLecture, referrer: DiaryWriteReferrer) {
        self.target = target
        self.referrer = referrer
    }

    func getClassTypes() async throws {
        classTypes = try await repository.fetchClassTypeList()
    }

    func loadQuestionnaire() async {
        questionnaireState = .loading

        do {
            analyticsLogger.logEvent(AnalyticsAction.diaryFirstSectionDone)
            let questionnaire = try await repository.fetchQuestionnaire(
                for: target.lectureID,
                with: selectedClassTypes.selected
            )
            nextLecture = questionnaire.nextLecture
            questionnaireState = .loaded(questionnaire.questions.sorted { $0.id < $1.id })
            // The questions step is reached only once they are shown.
            if progress == .selectingActivity {
                progress = .answeringQuestions
            }
        } catch {
            questionnaireState = .failed
        }
    }

    func toggleClassType(_ classType: String) {
        if selectedClassTypes.selected.contains(classType) {
            selectedClassTypes.selected.removeAll { $0 == classType }
        } else {
            selectedClassTypes.selected.append(classType)
        }
    }

    func selectAnswer(questionID: DiaryQuestionID, answerIndex: Int) {
        selectedAnswers[questionID] = answerIndex
    }

    func submitDiary() async throws {
        let previousProgress: WriteProgress
        switch progress {
        case .submitting, .finished:
            // Throw rather than return so the caller does not show the confirm screen for a duplicate tap.
            throw CancellationError()
        case .selectingActivity, .answeringQuestions:
            previousProgress = progress
        }
        progress = .submitting(exitRequested: false)

        let questionAnswers = selectedAnswers.map { questionID, answerIndex in
            QuestionAnswer(questionID: questionID, answerIndex: answerIndex)
        }
        let hasComment = !extraComment.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let selectedClassTypes = selectedClassTypes.selected
        // Computed before the request so the log matches what was submitted even if the selection changes meanwhile.
        let selectedClassTypeIDs = selectedClassTypes.compactMap { content in
            classTypes.first { $0.content == content }?.id
        }

        let submission = DiarySubmission(
            lectureID: target.lectureID,
            dailyClassTypes: selectedClassTypes,
            questionAnswers: questionAnswers,
            comment: hasComment ? extraComment : nil
        )

        do {
            try await repository.submitDiary(submission)
        } catch {
            if progress == .submitting(exitRequested: true) {
                // The user left while the request was in flight; count it as an exit now that it failed.
                logExit(step: .questions)
                // The screen is already gone, so do not surface the error (ErrorAlertHandler ignores cancellation).
                throw CancellationError()
            }
            progress = previousProgress
            throw error
        }

        progress = .finished
        analyticsLogger.logEvent(
            AnalyticsAction.diarySubmitted(
                .init(
                    activityTypeIDs: selectedClassTypeIDs,
                    hasComment: hasComment,
                    referrer: referrer
                )
            )
        )
    }

    /// Logs `diary_write_exit` when the user leaves the write screen without submitting.
    /// If a submission is in flight, the exit is logged only when that submission fails.
    func logExitWithoutSubmit() {
        switch progress {
        case .selectingActivity:
            logExit(step: .activity)
        case .answeringQuestions:
            logExit(step: .questions)
        case .submitting:
            progress = .submitting(exitRequested: true)
        case .finished:
            return
        }
    }

    private func logExit(step: DiaryWriteExitParameter.Step) {
        progress = .finished
        analyticsLogger.logEvent(AnalyticsAction.diaryWriteExit(.init(step: step, referrer: referrer)))
    }
}

extension EditLectureDiaryViewModel {
    enum WriteProgress: Equatable {
        case selectingActivity
        case answeringQuestions
        /// `exitRequested` is set when the user leaves while the request is in flight.
        case submitting(exitRequested: Bool)
        /// Submitted or exit logged. Nothing is logged or submitted after this.
        case finished
    }

    enum QuestionnaireState {
        case loading
        case loaded([QuestionItem])
        case failed
    }
}
#endif
