//
//  CursorPage.swift
//  SNUTT
//
//  Copyright © 2026 wafflestudio.com. All rights reserved.
//

/// A page of items returned by a cursor-paginated endpoint.
struct CursorPage<Item: Sendable & Equatable>: Equatable, Sendable {
    let items: [Item]
    /// The cursor for the next page, or `nil` when this is the last page.
    let nextCursor: EvaluationCursor?
}

/// Items accumulated across cursor-paginated requests.
struct PagedContent<Item: Identifiable & Sendable & Equatable>: Equatable, Sendable where Item.ID: Sendable {
    private(set) var items: [Item]
    private(set) var nextCursor: EvaluationCursor?

    init(items: [Item] = [], nextCursor: EvaluationCursor? = nil) {
        self.items = items
        self.nextCursor = nextCursor
    }

    init(_ page: CursorPage<Item>) {
        self.init(items: page.items, nextCursor: page.nextCursor)
    }

    func appending(_ page: CursorPage<Item>) -> PagedContent {
        var seenIDs = Set(items.map(\.id))
        let newItems = page.items.filter { seenIDs.insert($0.id).inserted }
        return PagedContent(items: items + newItems, nextCursor: page.nextCursor)
    }

    /// Replaces the item with `id` by what `transform` returns for it, or removes it on `nil`.
    mutating func replace(_ id: Item.ID, with transform: (Item) -> Item?) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        if let item = transform(items[index]) {
            items[index] = item
        } else {
            items.remove(at: index)
        }
    }
}
