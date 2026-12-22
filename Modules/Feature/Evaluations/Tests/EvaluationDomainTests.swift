import Foundation
import Testing
import TimetableInterface

@testable import Evaluations

struct EvaluationDomainTests {
    @Test func draftRequiresEveryFieldBeforeSubmission() {
        var draft = EvaluationDraft()
        #expect(draft.submission == nil)

        draft.rating = 4
        draft.scores = [.gradeSatisfaction: 3, .teachingSkill: 4, .gains: 5]
        draft.content = String(repeating: "가", count: EvaluationValidation.minimumContentLength)
        #expect(draft.submission == nil)

        draft.scores[.lifeBalance] = 2
        let submission = try? #require(draft.submission)
        #expect(submission?.scores.lifeBalance == 2)
    }

    @Test func draftCountsContentWithoutSurroundingWhitespace() {
        var draft = EvaluationDraft()
        draft.content = "   " + String(repeating: "a", count: EvaluationValidation.minimumContentLength - 1) + "\n\n"
        #expect(!draft.meetsMinimumContentLength)
        draft.content += "b"
        #expect(draft.meetsMinimumContentLength)
    }

    @Test func draftRejectsRatingsTheServerWouldRefuse() {
        var draft = EvaluationDraft()
        draft.rating = 0.5
        draft.scores = [.gradeSatisfaction: 3, .teachingSkill: 4, .gains: 5, .lifeBalance: 1]
        draft.content = String(repeating: "가", count: EvaluationValidation.minimumContentLength)
        #expect(draft.submission == nil)

        draft.rating = 1
        #expect(draft.submission != nil)

        draft.scores[.gains] = 0.5
        #expect(draft.submission == nil)

        draft.scores[.gains] = 3.5
        #expect(draft.submission == nil)
    }

    @Test func editingAsksAgainForHalfStarRatings() {
        let evaluation = LectureEvaluation(
            id: 1,
            lectureID: 1,
            rating: 4.5,
            scores: EvaluationScores(gradeSatisfaction: 3, teachingSkill: 4.5, gains: 5, lifeBalance: 2),
            content: "내용",
            quarter: Quarter(year: 2025, semester: .first),
            like: EvaluationLike(count: 0, isLiked: false),
            permissions: .modify
        )

        let draft = EvaluationDraft(editing: evaluation)

        #expect(draft.rating == nil)
        #expect(draft.scores == [.gradeSatisfaction: 3, .gains: 5, .lifeBalance: 2])
    }

    @Test func submissionNeedsTheMinimumLengthAndTrimsContent() {
        var draft = EvaluationDraft()
        draft.rating = 4
        draft.scores = [.gradeSatisfaction: 3, .teachingSkill: 4, .gains: 5, .lifeBalance: 1]
        let content = String(repeating: "가", count: EvaluationValidation.minimumContentLength)
        draft.content = String(content.dropLast()) + "   "
        #expect(draft.submission == nil)

        draft.content = "  " + content + "\n"
        #expect(draft.submission?.content == content)
    }

    @Test func englishCountsUseSingularAndPluralForms() throws {
        let path = try #require(EvaluationsResources.bundle.path(forResource: "en", ofType: "lproj"))
        let english = try #require(Bundle(path: path))
        // The plural form follows the locale the string is formatted in, which is English when the app is.
        func text(_ key: String, _ count: Int) -> String {
            String(
                format: english.localizedString(forKey: key, value: nil, table: nil),
                locale: Locale(identifier: "en"),
                count
            )
        }

        #expect(text("lecture.credit", 1) == "1 credit")
        #expect(text("lecture.credit", 3) == "3 credits")
        #expect(text("rating.evaluationCount.accessibility", 1) == "1 review")
        #expect(text("filter.active.accessibility", 2) == "2 filters applied")
        #expect(text("edit.likeResetNotice", 1) == "Editing this review resets its 1 like.")
    }

    @Test func starsAgreeWithTheRatingText() {
        #expect(3.99.ratingText == "4.0")
        #expect(EvaluationStarGlyph.Fill(rating: 3.99.displayedRating, position: 4) == .full)
        #expect(3.94.ratingText == "3.9")
        #expect(EvaluationStarGlyph.Fill(rating: 3.94.displayedRating, position: 4) == .half)
    }

    @Test func quarterShowsTwoDigitsOfTheYear() {
        let text = Quarter(year: 2009, semester: .first).evaluationDisplayText
        #expect(text.contains("09"))
    }

    @Test func likeToggleAdjustsCount() {
        let like = EvaluationLike(count: 3, isLiked: false)
        #expect(like.toggled() == EvaluationLike(count: 4, isLiked: true))
        #expect(like.toggled().toggled() == like)
        #expect(EvaluationLike(count: 0, isLiked: true).toggled().count == 0)
    }

    @Test func pagedContentAppendsWithoutDuplicates() {
        let first = LectureEvaluation.stub(id: 1)
        let second = LectureEvaluation.stub(id: 2)
        let content = PagedContent(CursorPage(items: [first], nextCursor: "a"))
            .appending(CursorPage(items: [first, second], nextCursor: nil))

        #expect(content.items.map(\.id) == [1, 2])
        #expect(content.nextCursor == nil)
    }

    @Test func searchQueryNeedsTextOrTags() {
        #expect(!LectureSearchQuery(text: "  ", tags: []).isSearchable)
        #expect(LectureSearchQuery(text: "인공지능", tags: []).isSearchable)
        #expect(LectureSearchQuery(text: "", tags: [.academicYear("1학년")]).isSearchable)
    }
}
