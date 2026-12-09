import TVServices

/// Minimal Top Shelf extension: one section with one item. Uses no App Group.
final class ContentProvider: TVTopShelfContentProvider {
    override func loadTopShelfContent(completionHandler: @escaping (TVTopShelfContent?) -> Void) {
        let item = TVTopShelfSectionedItem(identifier: "diag-item")
        item.title = "Top Shelf extension is running"
        let section = TVTopShelfItemCollection(items: [item])
        section.title = "Sideload diagnostic"
        completionHandler(TVTopShelfSectionedContent(sections: [section]))
    }
}
