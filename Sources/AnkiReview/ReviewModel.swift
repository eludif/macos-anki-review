import AnkiReviewCore
import Foundation
import Observation

enum Notice: Equatable {
    case done, empty
    case error(ReviewError)

    var text: String {
        switch self {
        case .done: "No more cards to review in this session."
        case .empty: "No decks available. Open an Anki profile and reload."
        case .error(let error): error.message
        }
    }
}

enum Action { case decks, launch, start, reveal, grade }

@MainActor @Observable
final class ReviewModel {
    private let anki = AnkiConnect()

    var decks: [String] = []
    var selectedDeck: String = UserDefaults.standard.string(forKey: "selectedDeck") ?? "" {
        didSet { UserDefaults.standard.set(selectedDeck, forKey: "selectedDeck") }
    }
    var card: Card?
    var revealed = false
    var choosingDeck = false
    var action: Action?
    var notice: Notice?

    var busy: Bool { action != nil }
    var unreachable: Bool { notice == .error(.connection) }

    /// Called whenever the popup opens. Skipped after a failed grade so the warning stays visible.
    func popupOpened() {
        if card == nil, !busy, notice != .error(.grade) { run(.decks) }
    }

    func chooseDeck() {
        card = nil
        revealed = false
        notice = nil
        choosingDeck = true
    }

    func pick(_ deck: String) {
        selectedDeck = deck
        choosingDeck = false
    }

    func run(_ operation: Action, ease: Int = 0) {
        guard !busy else { return }
        action = operation
        notice = nil
        Task { await perform(operation, ease: ease) }
    }

    private func perform(_ operation: Action, ease: Int) async {
        defer { action = nil }
        do throws(ReviewError) {
            switch operation {
            case .decks, .launch:
                decks = operation == .decks ? try await anki.decks() : try await AnkiLauncher.launch(using: anki)
                if !decks.contains(selectedDeck) { selectedDeck = decks.first ?? "" }
                notice = decks.isEmpty ? .empty : nil
                return
            case .start:
                card = try await anki.start(deck: selectedDeck)
            case .reveal:
                guard let card else { return }
                self.card = try await anki.reveal(card)
            case .grade:
                guard let card else { return }
                self.card = try await anki.grade(card, ease: ease)
            }
            revealed = operation == .reveal && card != nil
            if card == nil { notice = .done }
        } catch {
            card = nil
            revealed = false
            // After a grade request fails mid-flight, Anki may or may not have recorded it.
            let shown = operation == .grade && error != .changed ? .grade : AnkiLauncher.diagnose(error)
            notice = .error(shown)
        }
    }
}
