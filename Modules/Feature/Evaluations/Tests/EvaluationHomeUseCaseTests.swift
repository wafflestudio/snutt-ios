import Testing
import TimetableInterface

@testable import Evaluations

struct EvaluationHomeUseCaseTests {
    @Test func loadHomeUsesRecommendedFeedAndGroupsTakenLectures() async throws {
        let repository = StubEvaluationRepository(
            takenLectures: [
                .stub(id: 1, quarter: Quarter(year: 2025, semester: .first), averageRating: 4.5),
                .stub(
                    id: 2,
                    quarter: Quarter(year: 2025, semester: .second),
                    recentEvaluations: [.stub(id: 20, lectureID: 2)]
                ),
                .stub(id: 3, quarter: Quarter(year: 2025, semester: .first)),
            ]
        )

        let home = try await EvaluationHomeUseCase(repository: repository).loadHome()

        #expect(home.selectedSort == .recommended)
        #expect(home.mainFeed == repository.feeds.value[.recommended])
        #expect(
            home.takenLectureGroups.map(\.quarter) == [
                Quarter(year: 2025, semester: .second), Quarter(year: 2025, semester: .first),
            ]
        )
        #expect(home.takenLectureGroups[1].lectures.map(\.id) == [1, 3])
        #expect(home.takenLectureGroups[1].lectures[0].averageRating == 4.5)
        #expect(home.takenLectureGroups[0].lectures[0].recentEvaluations.map(\.id) == [20])
    }
}
