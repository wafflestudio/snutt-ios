#if FEATURE_LECTURE_DIARY
//
//  EditLectureDiaryScene.swift
//  SNUTT
//
//  Copyright © 2025 wafflestudio.com. All rights reserved.
//

import Dependencies
import LectureDiaryInterface
import SettingsInterface
import SharedUIComponents
import SwiftUI
import TimetableInterface

extension View {
    public func overlayLectureDiarySheet(
        _ item: Binding<LectureDiaryWriteRoute?>,
        onDismiss: @escaping () -> Void = {}
    ) -> some View {
        modifier(LectureDiarySheetModifier(item: item, onDismiss: onDismiss))
    }
}

private struct LectureDiarySheetModifier: ViewModifier {
    @Binding var item: LectureDiaryWriteRoute?
    let onDismiss: () -> Void

    /// The next lecture's diary, presented only after the current cover finishes dismissing.
    @State private var pendingRoute: LectureDiaryWriteRoute?

    func body(content: Content) -> some View {
        content
            .fullScreenCover(item: $item, onDismiss: handleDismiss) { route in
                EditLectureDiaryScene(route: route) { nextRoute in
                    pendingRoute = nextRoute
                }
            }
    }

    private func handleDismiss() {
        onDismiss()
        if let pendingRoute {
            self.pendingRoute = nil
            item = pendingRoute
        }
    }
}

struct EditLectureDiaryScene: View {

    @Environment(\.dismiss) private var dismiss
    @Environment(\.errorAlertHandler) private var errorAlertHandler

    @Dependency(\.notificationCenter) private var notificationCenter

    @State private var viewModel: EditLectureDiaryViewModel
    @State private var showCancelAlert = false
    @State private var showConfirmView = false
    @State private var actionAfterConfirm: ActionAfterConfirm?
    @State private var showNextSection = false
    @State private var detailQuestionPosition: Int?

    /// Called with the next lecture's route before this screen dismisses, so the presenter can show it afterwards.
    private let onWriteNext: (LectureDiaryWriteRoute) -> Void

    init(route: LectureDiaryWriteRoute, onWriteNext: @escaping (LectureDiaryWriteRoute) -> Void = { _ in }) {
        _viewModel = State(
            initialValue: EditLectureDiaryViewModel(target: route.target, referrer: route.referrer)
        )
        self.onWriteNext = onWriteNext
    }

    private var isClassTypeConfirmEnabled: Bool {
        !viewModel.selectedClassTypes.selected.isEmpty
    }

    public var body: some View {
        ZStack(alignment: .top) {
            Rectangle()
                .foregroundStyle(Color.sceneBackground)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                headerView

                GeometryReader { proxy in
                    ScrollView {
                        VStack(spacing: 16) {
                            step1ClassTypeSelection
                                .id(0)

                            if showNextSection {
                                step2QuestionAnswers
                                    .id(1)
                                extraCommentSection
                                submitButton
                                Spacer()
                            } else {
                                Spacer(minLength: 0)
                                setNotificationButton
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 24)
                        .frame(minHeight: proxy.size.height)
                    }
                    .scrollPosition(id: $detailQuestionPosition, anchor: .top)
                    .animation(.easeInOut(duration: 0.3), value: detailQuestionPosition)
                }
            }
        }
        .analyticsScreen(.diaryWrite(referrer: viewModel.referrer))
        .onDisappear {
            // Covers the X button, the notification settings button, and the cover being replaced by another lecture.
            // No-op once submitted; deferred while a submission is in flight.
            viewModel.logExitWithoutSubmit()
        }
        .task {
            getClassTypes()
        }
        .fullScreenCover(isPresented: $showConfirmView) {
            confirmView
        }
        .onChange(of: showConfirmView) { _, isShowing in
            guard !isShowing else { return }
            switch actionAfterConfirm {
            case .writeNext(let nextLecture):
                onWriteNext(
                    LectureDiaryWriteRoute(
                        target: .init(lectureID: LectureID(rawValue: nextLecture.id), lectureTitle: nextLecture.title),
                        referrer: .next
                    )
                )
            case .writeReview:
                notificationCenter.post(NavigateToReviewMessage())
            case nil:
                break
            }
            dismiss()
        }
    }

    /// Like Android: offer the next lecture's diary if the server returned one, otherwise a course review.
    private var confirmView: some View {
        let nextLecture = viewModel.nextLecture
        return LectureDiaryConfirmView(displayMode: nextLecture == nil ? .semesterEnd : .reviewMore) {
            actionAfterConfirm = nextLecture.map { .writeNext($0) } ?? .writeReview
        }
    }

    private var headerView: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(LectureDiaryStrings.lectureDiaryEditHeaderTitle(viewModel.target.lectureTitle))
                        .font(.systemFont(ofSize: 17, weight: .bold), lineHeightMultiple: 1.45)

                    Text(LectureDiaryStrings.lectureDiaryEditHeaderSubtitle)
                        .font(.system(size: 14))
                        .foregroundStyle(Color.subtitleForeground)
                }

                Spacer()

                Button {
                    showCancelAlert = true
                } label: {
                    LectureDiaryAsset.xmark.swiftUIImage
                }
                .disabled(viewModel.isSubmitting)
            }
            .padding(.horizontal, 24)
            .padding(.top, 44)
            .padding(.bottom, 24)
            .background(Color.cardBackground)
        }
        .overlay(alignment: .bottom) {
            Divider()
                .frame(height: 0.4)
        }
        .shadow(color: .black.opacity(0.02), radius: 12, y: 6)
        .alert(
            LectureDiaryStrings.lectureDiaryEditCancelAlert,
            isPresented: $showCancelAlert
        ) {
            Button(LectureDiaryStrings.lectureDiaryCancel, role: .cancel) {}
            Button(LectureDiaryStrings.lectureDiaryConfirm, role: .destructive) {
                dismiss()
            }
        }
    }

    private var step1ClassTypeSelection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(LectureDiaryStrings.lectureDiaryEditClassTypeQuestion)
                    .font(.system(size: 15, weight: .semibold))
                Text(LectureDiaryStrings.lectureDiaryEditClassTypeMultiple)
                    .font(.system(size: 13))
                    .foregroundStyle(SharedUIComponentsAsset.alternative.swiftUIColor)
            }

            WrappedOptionChipList(
                selectedOptions: Binding(
                    get: {
                        viewModel.classTypes.filter { viewModel.selectedClassTypes.selected.contains($0.content) }
                    },
                    set: { viewModel.selectedClassTypes = .init(selected: $0.map(\.content)) }
                ),
                answerOptions: viewModel.classTypes,
                allowMultiple: true
            )

            HStack {
                Spacer()
                Button {
                    Task {
                        await viewModel.loadQuestionnaire()
                    }
                    showNextSection = true
                    Task {
                        try? await Task.sleep(for: .milliseconds(500))
                        detailQuestionPosition = 1
                    }
                } label: {
                    Text(LectureDiaryStrings.lectureDiaryEditDone)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(
                            isClassTypeConfirmEnabled
                                ? Color.enabledButtonLabel
                                : Color.disabledButtonLabel
                        )
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                .disabled(!isClassTypeConfirmEnabled)
            }
        }
        .padding([.horizontal, .bottom], 20)
        .padding(.top, 24)
        .background(Color.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    @ViewBuilder
    private var step2QuestionAnswers: some View {
        if case .loaded(let questions) = viewModel.questionnaireState {
            VStack(spacing: 20) {
                ForEach(questions, id: \.id) { question in
                    QuestionAnswerSection(
                        questionItem: question,
                        allowMultipleAnswers: false,
                        onAnswerSelected: { selectedOptions in
                            if let firstOption = selectedOptions.first,
                                let answerIndex = question.options.firstIndex(of: firstOption)
                            {
                                viewModel.selectAnswer(questionID: question.id, answerIndex: answerIndex)
                            }
                        }
                    )

                    if question.id != questions.last?.id {
                        Divider()
                            .frame(height: 0.8)
                            .foregroundStyle(Color.questionDivider)
                    }
                }
            }
            .padding(20)
            .background(Color.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }

    private var extraCommentSection: some View {
        ExtraReviewSection(extraReview: $viewModel.extraComment)
    }

    private var submitButton: some View {
        HStack {
            Spacer()
            RoundedRectButton(
                label: LectureDiaryStrings.lectureDiaryEditNext,
                type: .medium
            ) {
                submitDiary()
            }
            .disabled(!viewModel.canSubmit)
            .frame(width: 122)
        }
        .padding(.top, 4)
        .padding(.bottom, 40)
    }

    private var setNotificationButton: some View {
        VStack(spacing: 2) {
            Text(LectureDiaryStrings.lectureDiaryEditSetNotificationLabel)
                .font(.systemFont(ofSize: 13), lineHeightMultiple: 1.45)
                .multilineTextAlignment(.center)
            Button {
                notificationCenter.post(NavigateToPushNotificationSettingsMessage())
                dismiss()
            } label: {
                HStack(spacing: 0) {
                    Text(LectureDiaryStrings.lectureDiaryEditSetNotificationButtonLabel)
                        .font(.system(size: 14, weight: .medium))
                    LectureDiaryAsset.chevronRightDark.swiftUIImage
                }
            }
            .padding(.vertical, 6)
            .padding(.leading, 12)
            .padding(.trailing, 8)
        }
        .foregroundStyle(Color.setNotificationLabel)
        .padding(.bottom, 16)
    }

    private func getClassTypes() {
        errorAlertHandler.withAlert {
            try await viewModel.getClassTypes()
        }
    }

    private func submitDiary() {
        errorAlertHandler.withAlert {
            try await viewModel.submitDiary()
            showConfirmView = true
        }
    }
}

extension EditLectureDiaryScene {
    private enum ActionAfterConfirm {
        case writeNext(NextLecture)
        case writeReview
    }
}

#Preview {
    EditLectureDiaryScene(
        route: .init(target: .init(lectureID: "1", lectureTitle: "컴퓨터의 개념 및 실습"), referrer: .push)
    )
}
#endif
