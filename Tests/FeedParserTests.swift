import Foundation
import Testing
@testable import Manager0001

@Suite struct FeedParserTests {
    private let rss = """
    <?xml version="1.0" encoding="UTF-8"?>
    <rss xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:content="http://purl.org/rss/1.0/modules/content/" xmlns:media="http://search.yahoo.com/mrss/" version="2.0">
      <channel>
        <title><![CDATA[BBC Sport]]></title>
        <description><![CDATA[BBC Sport - Football]]></description>
        <link>https://www.bbc.co.uk/sport/football</link>
        <image><url>http://example.com/logo.gif</url><title>BBC Sport</title><link>https://www.bbc.co.uk/sport</link></image>
        <item>
          <title><![CDATA[Emery signs new Villa deal until 2031]]></title>
          <description><![CDATA[Aston Villa manager Unai Emery signs a new contract that runs until 2031.]]></description>
          <link>https://www.bbc.co.uk/sport/football/articles/c6z0v0r9n5vko?at_medium=RSS&amp;at_campaign=rss</link>
          <guid isPermaLink="false">https://www.bbc.co.uk/sport/football/articles/c6z0v0r9n5vko#0</guid>
          <pubDate>Thu, 10 Dec 2026 11:03:43 GMT</pubDate>
          <media:thumbnail width="240" height="135" url="https://example.com/a.jpg"/>
        </item>
        <item>
          <title>Liverpool &amp; Porto: what we learned</title>
          <description>&lt;p&gt;A &lt;b&gt;flat&lt;/b&gt; night in Portugal&amp;#8217;s second city.&lt;/p&gt;&lt;img src="x.jpg"/&gt;</description>
          <link>https://example.com/porto</link>
          <content:encoded><![CDATA[<p>The full article body must never be stored.</p>]]></content:encoded>
          <pubDate>Wed, 9 Dec 2026 22:05:14 +0100</pubDate>
          <media:group><media:title>A nested title that is not the headline</media:title></media:group>
        </item>
        <item>
          <title>No link here</title>
          <description>Skipped.</description>
        </item>
        <item>
          <title>Guid as the link</title>
          <guid>https://example.com/from-guid</guid>
        </item>
      </channel>
    </rss>
    """

    private let atom = """
    <?xml version="1.0" encoding="utf-8"?>
    <feed xmlns="http://www.w3.org/2005/Atom">
      <title>Club News</title>
      <updated>2026-12-10T12:00:00Z</updated>
      <entry>
        <title type="html">Inter &amp;amp; Juventus share the points</title>
        <link rel="self" href="https://example.com/api/1"/>
        <link rel="alternate" type="text/html" href="https://example.com/inter-juve"/>
        <id>tag:example.com,2026:1</id>
        <updated>2026-12-10T09:15:00Z</updated>
        <published>2026-12-09T21:45:00.000Z</published>
        <summary type="html">&lt;p&gt;A late equaliser at San Siro.&lt;/p&gt;</summary>
        <content type="html">&lt;p&gt;Full body, never stored.&lt;/p&gt;</content>
      </entry>
      <entry>
        <title>Second entry</title>
        <link href="https://example.com/second"/>
        <updated>2026-12-08T10:00:00+01:00</updated>
      </entry>
    </feed>
    """

    @Test func parsesRSS2() throws {
        let feed = try FeedParser.parse(Data(rss.utf8))
        #expect(feed.title == "BBC Sport")
        #expect(feed.items.count == 3)

        let first = feed.items[0]
        #expect(first.title == "Emery signs new Villa deal until 2031")
        #expect(first.link == "https://www.bbc.co.uk/sport/football/articles/c6z0v0r9n5vko?at_medium=RSS&at_campaign=rss")
        #expect(first.summary == "Aston Villa manager Unai Emery signs a new contract that runs until 2031.")
        #expect(first.published == Fixtures.date("2026-12-10T11:03:43Z"))

        // HTML is stripped, entities decoded, and content:encoded is ignored.
        let second = feed.items[1]
        #expect(second.title == "Liverpool & Porto: what we learned")
        #expect(second.summary == "A flat night in Portugal\u{2019}s second city.")
        #expect(second.published == Fixtures.date("2026-12-09T21:05:14Z"))
        #expect(!feed.items.contains { $0.summary.contains("full article") || $0.title.contains("nested") })

        // An item with no link is skipped; a permalink guid stands in for a missing link.
        #expect(feed.items[2].link == "https://example.com/from-guid")
        #expect(feed.items[2].published == nil)
    }

    @Test func parsesAtom() throws {
        let feed = try FeedParser.parse(Data(atom.utf8))
        #expect(feed.title == "Club News")
        #expect(feed.items.count == 2)
        let first = feed.items[0]
        #expect(first.title == "Inter & Juventus share the points")
        #expect(first.link == "https://example.com/inter-juve")
        #expect(first.summary == "A late equaliser at San Siro.")
        #expect(first.published == Fixtures.date("2026-12-09T21:45:00Z"))
        #expect(feed.items[1].link == "https://example.com/second")
        #expect(feed.items[1].published == Fixtures.date("2026-12-08T09:00:00Z"))
        #expect(feed.items[1].summary.isEmpty)
    }

    @Test func aggregatorSourceElementIsRead() throws {
        let xml = """
        <rss version="2.0"><channel><title>"Liverpool FC" - Google News</title>
        <item><title>Liverpool beaten by Porto - BBC Sport</title><link>https://news.google.com/rss/articles/abc</link>
        <pubDate>Wed, 09 Dec 2026 22:05:14 GMT</pubDate><description>&lt;a href="x"&gt;Liverpool beaten by Porto&lt;/a&gt;</description>
        <source url="https://www.bbc.co.uk">BBC Sport</source></item></channel></rss>
        """
        let feed = try FeedParser.parse(Data(xml.utf8))
        #expect(feed.items[0].sourceName == "BBC Sport")
        #expect(feed.items[0].title == "Liverpool beaten by Porto - BBC Sport")
    }

    @Test func summariesAreTrimmedTo280Characters() throws {
        let long = String(repeating: "word ", count: 120)
        let xml = "<rss version=\"2.0\"><channel><title>T</title><item><title>Long</title><link>https://example.com/long</link><description>\(long)</description></item></channel></rss>"
        let feed = try FeedParser.parse(Data(xml.utf8))
        #expect(feed.items[0].summary.count <= 280)
        #expect(feed.items[0].summary.hasSuffix("..."))
    }

    @Test func rejectsThingsThatAreNotFeeds() {
        #expect(throws: FeedParseError.notAFeed) {
            _ = try FeedParser.parse(Data("<html><body>404</body></html>".utf8))
        }
        #expect(throws: (any Error).self) {
            _ = try FeedParser.parse(Data("not xml at all".utf8))
        }
    }

    @Test func cleansText() {
        #expect(FeedText.clean("  A   <b>bold</b>\n move&nbsp;&amp; more ", limit: 100) == "A bold move & more")
        #expect(FeedText.clean("Caf&#233; &#x27;quote&#x27;", limit: 100) == "Café 'quote'")
        #expect(FeedDate.parse("Thu, 10 Dec 2026 11:03:43 GMT") == Fixtures.date("2026-12-10T11:03:43Z"))
        #expect(FeedDate.parse("2026-12-10T12:17:25+01:00") == Fixtures.date("2026-12-10T11:17:25Z"))
        #expect(FeedDate.parse("yesterday") == nil)
    }
}
