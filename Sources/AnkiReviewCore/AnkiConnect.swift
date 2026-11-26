import Foundation

public enum ReviewError: Error, Equatable, Sendable {
    case connection       // AnkiConnect unreachable
    case refused          // nothing listening on 127.0.0.1:8765
    case addonMissing
    case api
    case response
    case deck
    case changed
    case grade
    case ankiMissing
    case ankiRunning
    case launchPending
    case launchFailed
    case launchTimeout

    public var message: String {
        switch self {
        case .connection, .refused:
            "Nothing answered on 127.0.0.1:8765, where AnkiConnect listens. Start Anki, or open it and check that AnkiConnect is enabled in Tools → Add-ons."
        case .addonMissing:
            "AnkiConnect was not found in the default Anki folder. In Anki Desktop, use Tools → Add-ons → Get Add-ons and enter 2055492159. Restart Anki once after installing, then try again."
        case .api: "AnkiConnect rejected the request. Check the add-on and Anki Desktop."
        case .response: "AnkiConnect returned an unexpected response."
        case .deck: "Anki could not start a review for this deck."
        case .changed: "The active card changed in Anki. Start the deck again."
        case .grade: "Check Anki Desktop to see whether the grade was saved before continuing."
        case .ankiMissing: "Anki Desktop could not be found. Install Anki and reload."
        case .ankiRunning: "Anki is already running. Check that AnkiConnect is enabled, then reload."
        case .launchPending: "Anki is already starting. Wait a moment and reload."
        case .launchFailed: "macOS could not launch Anki. Open Anki from the Applications folder."
        case .launchTimeout: "AnkiConnect did not respond after launch. Open Anki to check for a prompt."
        }
    }

    /// Errors that mean "Anki is not reachable", where offering a background launch helps.
    public var isUnreachable: Bool { self == .connection || self == .refused }
}

public enum Rating: String, Sendable {
    case again, hard, good, easy
    public var label: String { rawValue.capitalized }
}

public struct Card: Equatable, Sendable {
    public let id: Int
    public let front: String
    public let back: String
    /// Ratings in Anki's physical button order; the ease sent to Anki is index + 1.
    public let ratings: [Rating]
    /// Anki's next-interval labels for each rating ("<10m", "4d"), when AnkiConnect provides them.
    public let intervals: [String]

    public init(id: Int, front: String, back: String, ratings: [Rating], intervals: [String] = []) {
        self.id = id
        self.front = front
        self.back = back
        self.ratings = ratings
        self.intervals = intervals
    }
}

public struct DeckStats: Equatable, Sendable {
    public let new: Int
    public let learn: Int
    public let review: Int
    public init(new: Int, learn: Int, review: Int) {
        self.new = new
        self.learn = learn
        self.review = review
    }
    public var total: Int { new + learn + review }
}

/// Talks to the AnkiConnect add-on on its default local address, without an API key.
public struct AnkiConnect: Sendable {
    static let maxResponse = 2 * 1024 * 1024
    let endpoint = URL(string: "http://127.0.0.1:8765")!
    let session: URLSession

    public init() {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 3
        config.connectionProxyDictionary = [:]
        session = URLSession(configuration: config)
    }

    func request(_ action: String, _ params: [String: any Sendable] = [:]) async throws(ReviewError) -> Any {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        do {
            request.httpBody = try JSONSerialization.data(
                withJSONObject: ["action": action, "version": 6, "params": params])
        } catch { throw .response }

        let data: Data, response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError where error.code == .cannotConnectToHost {
            throw .refused
        } catch {
            throw .connection
        }

        guard (response as? HTTPURLResponse)?.statusCode == 200, data.count <= Self.maxResponse,
              let payload = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              payload.keys.contains("result"), payload.keys.contains("error")
        else { throw .response }
        guard payload["error"] is NSNull else { throw .api }
        return payload["result"] as Any
    }

    private func isTrue(_ value: Any) -> Bool {
        (value as? NSNumber).map { CFGetTypeID($0) == CFBooleanGetTypeID() && $0.boolValue } ?? false
    }

    public func decks() async throws(ReviewError) -> [String] {
        guard let names = try await request("deckNames") as? [String] else { throw .response }
        return names.prefix(5000).sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    public func currentCard() async throws(ReviewError) -> Card? {
        guard isTrue(try await request("guiReviewActive")) else { return nil }
        guard let card = try await request("guiCurrentCard") as? [String: Any],
              let id = (card["cardId"] as? NSNumber)?.intValue, id > 0,
              let buttons = card["buttons"] as? [Int],
              let question = card["question"] as? String,
              let answer = card["answer"] as? String
        else { throw .response }

        // Anki numbers the remaining buttons by physical position.
        let layouts: [Int: [Rating]] = [2: [.again, .good], 3: [.again, .good, .easy],
                                        4: [.again, .hard, .good, .easy]]
        guard buttons == Array(1...max(buttons.count, 1)), let ratings = layouts[buttons.count]
        else { throw .response }

        // Anki returns all four labels; keep the ones for the buttons this card shows.
        let labels = card["nextReviews"] as? [String] ?? []
        let intervals = labels.count == 4 && ratings.count < 4
            ? ratings.map { labels[[Rating.again, .hard, .good, .easy].firstIndex(of: $0)!] }
            : labels.count == ratings.count ? labels : []

        return Card(id: id, front: CardText.plain(question),
                    back: CardText.plain(CardText.answerOnly(answer)), ratings: ratings, intervals: intervals)
    }

    /// Today's due counts for one deck, as Anki's deck list shows them.
    public func stats(deck: String) async throws(ReviewError) -> DeckStats? {
        guard let all = try await request("getDeckStats", ["decks": [deck]]) as? [String: [String: Any]]
        else { throw .response }
        guard let entry = all.values.first(where: { $0["name"] as? String == deck }) else { return nil }
        guard let new = entry["new_count"] as? Int, let learn = entry["learn_count"] as? Int,
              let review = entry["review_count"] as? Int
        else { throw .response }
        return DeckStats(new: new, learn: learn, review: review)
    }

    public func start(deck: String) async throws(ReviewError) -> Card? {
        guard isTrue(try await request("guiDeckReview", ["name": deck])) else { throw .deck }
        return try await currentCard()
    }

    /// Re-reads the active card and fails if Anki moved on, so a click never lands on another card.
    private func verify(_ expected: Card) async throws(ReviewError) -> Card {
        guard let card = try await currentCard(), card.id == expected.id else { throw .changed }
        return card
    }

    public func reveal(_ card: Card) async throws(ReviewError) -> Card {
        let current = try await verify(card)
        guard isTrue(try await request("guiShowAnswer")) else { throw .changed }
        return current
    }

    public func grade(_ card: Card, ease: Int) async throws(ReviewError) -> Card? {
        let current = try await verify(card)
        guard (1...current.ratings.count).contains(ease) else { throw .changed }
        guard isTrue(try await request("guiAnswerCard", ["ease": ease])) else { throw .changed }
        return try await currentCard()
    }
}
