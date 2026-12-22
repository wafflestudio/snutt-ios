//
//  EvaluationPageLoader.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

/// Loads the next page of a cursor-paginated list as its last rows come on screen, one request at a time.
@MainActor
final class EvaluationPageLoader {
    /// How many rows from the end a row must be to ask for the next page.
    private static let prefetchDistance = 5

    private var isLoading = false

    /// Fetches the page after `content` when `id` is one of its last rows.
    ///
    /// Pagination is driven by scrolling, so a failure stays silent and the next row to appear retries.
    /// - Returns: The page and the cursor it was fetched with, for the caller to check that the list
    ///   is still the one it asked for. `nil` when there was nothing to load or the request failed.
    func nextPage<Item>(
        after id: Item.ID,
        of content: PagedContent<Item>,
        fetch: (_ cursor: EvaluationCursor) async throws -> CursorPage<Item>
    ) async -> (page: CursorPage<Item>, cursor: EvaluationCursor)? {
        guard let cursor = content.nextCursor,
            content.items.suffix(Self.prefetchDistance).contains(where: { $0.id == id }),
            !isLoading
        else { return nil }

        isLoading = true
        defer { isLoading = false }

        guard let page = try? await fetch(cursor) else { return nil }
        return (page, cursor)
    }
}
