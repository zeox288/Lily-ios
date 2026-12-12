import Foundation

extension YTMusic {
    func searchPage(_ query: String) async throws -> Page {
        async let top = try? topResult(query)
        async let songs = searchShelf(query, .songs, cacheChip: true)
        async let videos = try? searchShelf(query, .videos, retries: 0, cacheChip: true)
        async let artists = try? searchShelf(query, .artists, retries: 0, cacheChip: true)
        async let albums = try? searchShelf(query, .albums, retries: 0, cacheChip: true)
        async let playlists = try? searchShelf(query, .playlists, retries: 0, cacheChip: true)
        let sections = try await [top, songs, videos, artists, albums, playlists].compactMap(\.self)
        guard !sections.isEmpty else { throw YTMError(.notFound, String(localized: "لا توجد نتائج لـ \u{201C}\(query)\u{201D}")) }
        return Page(sections: sections)
    }

    func search(_ query: String, _ kind: SearchKind, retries: Int = InnerTube.retries) async throws -> Section? {
        try await searchShelf(query, kind, retries: retries, cacheChip: false)
    }

    private func searchShelf(
        _ query: String, _ kind: SearchKind, retries: Int = InnerTube.retries, cacheChip: Bool
    ) async throws -> Section? {
        try await shelf(query, kind, layout: .carousel, retries: retries, cacheChip: cacheChip)?.section.retitled(kind.title)
    }

    func searchPage(_ query: String, _ kind: SearchKind) async throws -> Page {
        let locale = innerTube.currentLocale()
        if let cached = apiCache.searchShelf(query: query, kind: kind, locale: locale) {
            return cached
        }
        guard let (section, shelf) = try await shelf(
            query, kind, layout: .grid, retries: InnerTube.retries, locale: locale, cacheChip: true
        ) else {
            let message = switch kind {
            case .songs: String(localized: "لا توجد أغاني لـ \u{201C}\(query)\u{201D}")
            case .videos: String(localized: "لا توجد فيديوهات لـ \u{201C}\(query)\u{201D}")
            case .artists: String(localized: "لا يوجد فنانون لـ \u{201C}\(query)\u{201D}")
            case .albums: String(localized: "لا توجد ألبومات لـ \u{201C}\(query)\u{201D}")
            case .playlists: String(localized: "لا توجد قوائم تشغيل لـ \u{201C}\(query)\u{201D}")
            case .podcasts: String(localized: "لا توجد حلقات بودكاست لـ \u{201C}\(query)\u{201D}")
            case .episodes: String(localized: "لا توجد حلقات لـ \u{201C}\(query)\u{201D}")
            }
            throw YTMError(.notFound, message)
        }
        return Self.chipPage(for: section, shelf: shelf)
    }

    static func chipPage(for section: Section, shelf: JSON) -> Page {
        let more = Renderers.continuation(shelf).map { Continuation.search(token: $0, stepsLeft: Self.searchSteps) }
        return Page(sections: [section.asSearchChip], more: more)
    }

    static func addingSearchBatch(
        _ batch: (items: [JSON], token: String?)?, to page: Page, stepsLeft: Int, language: String = InnerTube.english
    ) -> (page: Page, whole: Bool) {
        guard let batch else { return (page, false) }
        var page = page
        page.more = nil
        page.sections[0].append(batch.items, context: ItemContext(language: language))
        if let next = batch.token, !batch.items.isEmpty, stepsLeft > 1 {
            page.more = .search(token: next, stepsLeft: stepsLeft - 1)
        }
        return (page, true)
    }

    private static let searchSteps = 100

    private func shelf(
        _ query: String, _ kind: SearchKind, layout: CardLayout, retries: Int,
        locale: ContentLocale? = nil, cacheChip: Bool = false
    ) async throws -> (section: Section, shelf: JSON)? {
        let locale = locale ?? innerTube.currentLocale()
        let response = try await innerTube.post(
            "search", body: ["query": query, "params": kind.params], authenticated: false,
            retries: retries, fieldMask: FieldMasks.searchFiltered, locale: locale
        )
        return parseSearchShelf(response, query: query, kind: kind, layout: layout, locale: locale, cacheChip: cacheChip)
    }

    func parseSearchShelf(
        _ response: JSON, query: String, kind: SearchKind, layout: CardLayout,
        locale: ContentLocale, cacheChip: Bool = false
    ) -> (section: Section, shelf: JSON)? {
        let context = ItemContext(language: locale.hl)
        for wrapped in Renderers.sectionList(in: response)["contents"].array {
            if let (_, shelf) = wrapped.onlyValue, let section = Renderers.section(wrapped, context: context, mode: .radio, layout: layout) {
                if cacheChip {
                    apiCache.storeSearchShelf(Self.chipPage(for: section, shelf: shelf), query: query, kind: kind, locale: locale)
                }
                return (section, shelf)
            }
        }
        return nil
    }

    private func topResult(_ query: String) async throws -> Section? {
        let locale = innerTube.currentLocale()
        let response = try await innerTube.post(
            "search", body: ["query": query], authenticated: false, fieldMask: FieldMasks.searchTopResult, locale: locale
        )
        guard let lead = Renderers.section(Renderers.sectionList(in: response)["contents"][0], context: ItemContext(language: locale.hl)),
              case .cards(let cards) = lead, cards.layout == .top
        else { return nil }
        return lead
    }
}

public enum SearchKind: String, Codable, CaseIterable, Sendable {
    case songs, videos, artists, albums, playlists, podcasts, episodes

    var params: String {
        switch self {
        case .songs: "EgWKAQIIAWoQEAMQBBAJEAoQBRAREBAQFQ%3D%3D"
        case .videos: "EgWKAQIQAWoQEAMQBBAJEAoQBRAREBAQFQ%3D%3D"
        case .albums: "EgWKAQIYAWoQEAMQBBAJEAoQBRAREBAQFQ%3D%3D"
        case .artists: "EgWKAQIgAWoQEAMQBBAJEAoQBRAREBAQFQ%3D%3D"
        case .playlists: "EgeKAQQoADgBahIQAxAEEAkQDhAKEAUQERAQEBU%3D"
        case .podcasts: "EgWKAQJQAWoMEA4QChADEAQQCRAF"
        case .episodes: "EgWKAQJIAWoMEA4QChADEAQQCRAF"
        }
    }

    public var title: String {
        switch self {
        case .songs: String(localized: "الأغاني")
        case .videos: String(localized: "الفيديوهات")
        case .artists: String(localized: "الفنانون")
        case .albums: String(localized: "الألبومات")
        case .playlists: String(localized: "قوائم التشغيل")
        case .podcasts: String(localized: "البودكاست")
        case .episodes: String(localized: "الحلقات")
        }
    }
}

extension Section {
    func retitled(_ title: String) -> Section {
        switch self {
        case .tracks(var section):
            section.title = title
            section.more = nil
            return .tracks(section)
        case .cards(var section):
            section.title = title
            section.more = nil
            return .cards(section)
        }
    }

    var asSearchChip: Section {
        switch self {
        case .tracks(var section):
            section.title = ""
            section.more = nil
            return .tracks(section)
        case .cards(var section):
            section.title = ""
            section.more = nil
            section.layout = .grid
            return .cards(section)
        }
    }
}