import Dependencies
import Testing
import TimetableInterface

@testable import Evaluations

@MainActor
struct MyEvaluationsViewModelTests {
    /// The server orders evaluations by when they were written, so a semester's evaluations can be apart.
    @Test func groupsEvaluationsBySemesterWhateverOrderTheyArriveIn() async throws {
        let viewModel = withTestDependencies {
            $0.evaluationRepository = StubEvaluationRepository(
                myEvaluationFeed: [
                    .stub(id: 3, quarter: Quarter(year: 2025, semester: .first)),
                    .stub(id: 2, quarter: Quarter(year: 2025, semester: .second)),
                    .stub(id: 1, quarter: Quarter(year: 2025, semester: .first)),
                ]
            )
        } operation: {
            MyEvaluationsViewModel()
        }

        try await viewModel.load()

        let sections = try #require(viewModel.sections)
        #expect(sections.map { $0.items.map(\.id) } == [[2], [3, 1]])
        #expect(
            sections.map(\.quarter) == [
                Quarter(year: 2025, semester: .second), Quarter(year: 2025, semester: .first),
            ]
        )
    }
}
