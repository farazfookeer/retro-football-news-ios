import Foundation

struct HTTPResponse {
    var status: Int
    var data: Data
    var etag: String?
    var lastModified: String?
}

/// The only way the app talks to the network for feeds and match files. Mocked in tests.
protocol HTTPClient: Sendable {
    func get(_ url: URL, etag: String?, lastModified: String?, timeout: TimeInterval) async throws -> HTTPResponse
}

/// URLSession client with conditional requests and a polite user agent naming the app.
struct URLSessionHTTPClient: HTTPClient {
    static let userAgent = "Manager0001/0.1 (iOS football news reader; personal use)"

    func get(_ url: URL, etag: String?, lastModified: String?, timeout: TimeInterval) async throws -> HTTPResponse {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout)
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("application/rss+xml, application/atom+xml, application/xml, text/xml, application/json, text/calendar, */*;q=0.5", forHTTPHeaderField: "Accept")
        if let etag { request.setValue(etag, forHTTPHeaderField: "If-None-Match") }
        if let lastModified { request.setValue(lastModified, forHTTPHeaderField: "If-Modified-Since") }
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        return HTTPResponse(
            status: http.statusCode,
            data: data,
            etag: http.value(forHTTPHeaderField: "ETag"),
            lastModified: http.value(forHTTPHeaderField: "Last-Modified")
        )
    }
}

enum FeedFetchOutcome {
    case notModified
    case items([ParsedFeedItem], etag: String?, lastModified: String?)
    case failed(String)
}

/// Fetches one feed at most once per refresh, with a 10-second timeout.
struct FeedFetcher {
    var http: HTTPClient
    var timeout: TimeInterval = 10

    func fetch(url: String, etag: String?, lastModified: String?) async -> FeedFetchOutcome {
        guard let target = URL(string: url) else { return .failed(L("The feed address is not valid.")) }
        do {
            let response = try await http.get(target, etag: etag, lastModified: lastModified, timeout: timeout)
            if response.status == 304 { return .notModified }
            guard (200..<300).contains(response.status) else {
                return .failed(L("The server answered \(response.status)."))
            }
            do {
                let feed = try FeedParser.parse(response.data)
                return .items(feed.items, etag: response.etag, lastModified: response.lastModified)
            } catch FeedParseError.notAFeed {
                return .failed(L("This address did not return an RSS or Atom feed."))
            } catch {
                return .failed(L("The feed could not be read."))
            }
        } catch let error as URLError where error.code == .notConnectedToInternet || error.code == .networkConnectionLost || error.code == .dataNotAllowed {
            return .failed(FeedFetcher.offlineMessage)
        } catch let error as URLError where error.code == .timedOut {
            return .failed(L("The feed took too long to answer."))
        } catch {
            return .failed(L("The feed could not be reached."))
        }
    }

    static let offlineMessage = L("No connection.")
}
