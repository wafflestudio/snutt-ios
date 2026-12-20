//
//  LectureTimeConflictHandler.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

import APIClientInterface
import SharedUIComponents
import SwiftUI

@Observable
@MainActor
public final class LectureTimeConflictHandler: Sendable {
    fileprivate var pendingOperation: ConflictOperation?
    fileprivate var isConflictAlertPresented: Binding<Bool> {
        .init(
            get: {
                self.pendingOperation != nil
            },
            set: { _ in
                self.pendingOperation = nil
            }
        )
    }

    nonisolated init() {}

    @discardableResult public func withConflictHandling<T: Sendable>(
        operation: @escaping (_ overrideOnConflict: Bool) async throws -> T
    ) async throws -> T {
        do {
            return try await operation(false)
        } catch {
            guard let problem = error.serverProblem, problem.type == .lectureTimeOverlap else { throw error }
            return try await handleConflictError(operation: operation, problem: problem)
        }
    }

    private func handleConflictError<T: Sendable>(
        operation: @escaping (_ overrideOnConflict: Bool) async throws -> T,
        problem: ServerProblem
    ) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            pendingOperation = ConflictOperation(
                problem: problem,
                onConfirm: {
                    Task {
                        do {
                            let result = try await operation(true)
                            continuation.resume(returning: result)
                        } catch {
                            continuation.resume(throwing: error)
                        }
                    }
                },
                onCancel: {
                    continuation.resume(throwing: CancellationError())
                }
            )
        }
    }
}

private struct ConflictOperation {
    let problem: ServerProblem
    let onConfirm: @MainActor () -> Void
    let onCancel: @MainActor () -> Void
}

extension View {
    public func handleLectureTimeConflict() -> some View {
        modifier(LectureTimeConflictHandlingModifier())
    }
}

private struct LectureTimeConflictHandlingModifier: ViewModifier {
    @State private var conflictHandler = LectureTimeConflictHandler()
    public func body(content: Content) -> some View {
        content
            .environment(\.lectureTimeConflictHandler, conflictHandler)
            .alert(
                isPresented: conflictHandler.isConflictAlertPresented,
                error: conflictHandler.pendingOperation?.problem
            ) { _ in
                Button(SharedUIComponentsStrings.alertCancel, role: .cancel) {
                    conflictHandler.pendingOperation?.onCancel()
                }
                Button(TimetableStrings.editConflictForceAdd) {
                    conflictHandler.pendingOperation?.onConfirm()
                }
            } message: { problem in
                Text(problem.detail ?? "")
            }
    }
}

extension EnvironmentValues {
    @Entry public var lectureTimeConflictHandler: LectureTimeConflictHandler = .init()
}
