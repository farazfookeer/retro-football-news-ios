import Foundation

/// One entry read from an RSS 2.0 or Atom feed. Only the headline, the feed's own short
/// description, the date and the link are kept. Article bodies are never read or stored.
struct ParsedFeedItem: Hashable {
    var title: String
    var link: String
    var summary: String
    var published: Date?
    /// The publisher named by the entry itself (aggregator feeds carry a `<source>` element).
    var sourceName: String?
}

struct ParsedFeed {
    var title: String
    var items: [ParsedFeedItem]
}

enum FeedParseError: Error, Equatable {
    case notAFeed
    case malformed(String)
}

/// RSS 2.0 and Atom parser built on XMLParser. No third-party code.
final class FeedParser: NSObject, XMLParserDelegate {
    static func parse(_ data: Data) throws -> ParsedFeed {
        let delegate = FeedParser()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.shouldProcessNamespaces = false
        let ok = parser.parse()
        guard delegate.sawFeedRoot else { throw FeedParseError.notAFeed }
        if !ok, delegate.items.isEmpty {
            throw FeedParseError.malformed(parser.parserError?.localizedDescription ?? "The feed could not be read.")
        }
        return ParsedFeed(title: FeedText.clean(delegate.channelTitle, limit: 120), items: delegate.items)
    }

    private var sawFeedRoot = false
    private var isAtom = false
    private var channelTitle = ""
    private var items: [ParsedFeedItem] = []

    private var inItem = false
    private var path: [String] = []
    private var text = ""
    private var title = ""
    private var link = ""
    private var guid = ""
    private var guidIsPermalink = true
    private var summary = ""
    private var dateText = ""
    private var sourceName = ""

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String] = [:]) {
        let element = name.lowercased()
        if path.isEmpty {
            if element == "rss" || element == "rdf:rdf" { sawFeedRoot = true }
            if element == "feed" {
                sawFeedRoot = true
                isAtom = true
            }
        }
        path.append(element)
        text = ""
        if element == "item" || element == "entry" {
            inItem = true
            title = ""
            link = ""
            guid = ""
            guidIsPermalink = true
            summary = ""
            dateText = ""
            sourceName = ""
        }
        guard inItem else { return }
        if element == "link", let href = attributes["href"], !href.isEmpty {
            let rel = attributes["rel"] ?? "alternate"
            if rel == "alternate" || link.isEmpty { link = href }
        }
        if element == "guid" {
            guidIsPermalink = (attributes["isPermaLink"] ?? "true").lowercased() != "false"
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        text += string
    }

    func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
        text += String(data: CDATABlock, encoding: .utf8) ?? ""
    }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        let element = name.lowercased()
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        defer {
            if !path.isEmpty { path.removeLast() }
            text = ""
        }
        if !inItem {
            if element == "title", channelTitle.isEmpty, path.count <= 3 { channelTitle = value }
            return
        }
        // Only direct children of the item count; nested elements (media groups and so on) are ignored.
        let parent = path.count >= 2 ? path[path.count - 2] : ""
        let isDirectChild = parent == "item" || parent == "entry"
        switch element {
        case "item", "entry":
            finishItem()
            inItem = false
        case "title" where isDirectChild:
            title = value
        case "link" where isDirectChild:
            if !value.isEmpty, link.isEmpty { link = value }
        case "guid" where isDirectChild, "id" where isDirectChild:
            guid = value
        case "description" where isDirectChild, "summary" where isDirectChild:
            if summary.isEmpty { summary = value }
        case "pubdate" where isDirectChild, "published" where isDirectChild, "dc:date" where isDirectChild:
            if !value.isEmpty { dateText = value }
        case "updated" where isDirectChild:
            if dateText.isEmpty { dateText = value }
        case "source" where isDirectChild:
            sourceName = value
        default:
            break
        }
    }

    private func finishItem() {
        var finalLink = link
        if finalLink.isEmpty, guidIsPermalink, guid.lowercased().hasPrefix("http") { finalLink = guid }
        let cleanTitle = FeedText.clean(title, limit: 300)
        guard !finalLink.isEmpty, !cleanTitle.isEmpty else { return }
        items.append(
            ParsedFeedItem(
                title: cleanTitle,
                link: finalLink.trimmingCharacters(in: .whitespacesAndNewlines),
                summary: FeedText.clean(summary, limit: 280),
                published: FeedDate.parse(dateText),
                sourceName: sourceName.isEmpty ? nil : FeedText.clean(sourceName, limit: 80)
            )
        )
    }
}

/// Strips HTML and trims feed text.
enum FeedText {
    static func clean(_ raw: String, limit: Int) -> String {
        var text = raw
        // Decode entities first so encoded markup is stripped too, then drop tags.
        text = decodeEntities(text)
        text = text.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
        text = decodeEntities(text)
        text = text.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        if text.count > limit {
            let cut = text.prefix(limit - 3)
            if let space = cut.lastIndex(of: " "), cut.distance(from: cut.startIndex, to: space) > limit / 2 {
                text = String(cut[..<space]) + "..."
            } else {
                text = String(cut) + "..."
            }
        }
        return text
    }

    static func decodeEntities(_ text: String) -> String {
        guard text.contains("&") else { return text }
        var result = text
        let named: [String: String] = [
            "&amp;": "&", "&lt;": "<", "&gt;": ">", "&quot;": "\"", "&apos;": "'", "&#39;": "'",
            "&nbsp;": " ", "&rsquo;": "'", "&lsquo;": "'", "&rdquo;": "\"", "&ldquo;": "\"",
            "&ndash;": "-", "&mdash;": "-", "&hellip;": "...", "&pound;": "£", "&euro;": "€"
        ]
        for (entity, value) in named {
            result = result.replacingOccurrences(of: entity, with: value)
        }
        // Numeric entities such as &#8217; and &#x2019;.
        while let match = result.firstMatch(of: /&#(x?)([0-9a-fA-F]+);/) {
            let isHex = !match.1.isEmpty
            let scalar = UInt32(match.2, radix: isHex ? 16 : 10).flatMap { Unicode.Scalar($0) }
            result.replaceSubrange(match.range, with: scalar.map { String(Character($0)) } ?? "")
        }
        return result
    }
}

/// Date formats found in RSS (RFC 822) and Atom (ISO 8601) feeds.
enum FeedDate {
    private static let rfc822: [DateFormatter] = {
        ["EEE, dd MMM yyyy HH:mm:ss Z", "EEE, d MMM yyyy HH:mm:ss Z", "dd MMM yyyy HH:mm:ss Z",
         "EEE, dd MMM yyyy HH:mm:ss zzz", "EEE, d MMM yyyy HH:mm:ss zzz", "EEE, dd MMM yyyy HH:mm Z"].map { format in
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.timeZone = TimeZone(identifier: "UTC")
            f.dateFormat = format
            return f
        }
    }()

    static func parse(_ text: String) -> Date? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        for formatter in rfc822 {
            if let date = formatter.date(from: trimmed) { return date }
        }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = iso.date(from: trimmed) { return date }
        iso.formatOptions = [.withInternetDateTime]
        return iso.date(from: trimmed)
    }
}
