import AnkiReviewCore
import AppKit
import SwiftUI

struct ReviewView: View {
    let model: ReviewModel

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            Divider()
            content
                .padding(14)
        }
        .frame(width: 380)
        .onAppear { model.popupOpened() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            model.popupOpened()
        }
        .onExitCommand { NSApp.keyWindow?.close() }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 8) {
            deckMenu
            Spacer(minLength: 8)
            if model.busy {
                ProgressView().controlSize(.small)
            } else if model.card != nil, model.reviewed > 0 {
                Text("\(model.reviewed) reviewed")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            moreMenu
        }
        .frame(height: 24)
    }

    private var deckMenu: some View {
        Menu {
            if model.decks.isEmpty {
                Text("No decks")
            }
            ForEach(model.decks, id: \.self) { deck in
                Button {
                    model.pick(deck)
                } label: {
                    if deck == model.selectedDeck {
                        Label(Self.display(deck), systemImage: "checkmark")
                    } else {
                        Text(Self.display(deck))
                    }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "rectangle.stack.fill")
                    .foregroundStyle(.tint)
                Text(model.selectedDeck.isEmpty ? "Anki Review" : Self.display(model.selectedDeck))
                    .fontWeight(.semibold)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)
            }
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .disabled(model.busy || model.decks.isEmpty)
        .help("Choose deck")
    }

    private var moreMenu: some View {
        Menu {
            Button("Reload Decks") { model.run(.decks) }
                .disabled(model.busy)
            Button("Open Anki") { Self.openAnki() }
            Divider()
            Button("Quit Anki Review") { NSApp.terminate(nil) }
                .keyboardShortcut("q")
        } label: {
            Image(systemName: "ellipsis.circle")
                .font(.system(size: 15))
                .foregroundStyle(.secondary)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
    }

    // MARK: Content

    @ViewBuilder private var content: some View {
        if let card = model.card {
            reviewing(card)
        } else if case .error(let error) = model.notice {
            failure(error)
        } else if model.notice == .done {
            StatusView(symbol: "checkmark.circle.fill", tint: .green, title: "All caught up",
                       message: model.reviewed > 0
                           ? "You reviewed \(model.reviewed) card\(model.reviewed == 1 ? "" : "s") this session."
                           : "No more cards in this session.") {
                Button("Check Again") { model.run(.start) }
                    .buttonStyle(PanelButtonStyle())
            }
        } else if model.notice == .empty || (model.decks.isEmpty && !model.busy) {
            StatusView(symbol: "tray", tint: .secondary, title: "No decks",
                       message: "Open an Anki profile, then reload.") {
                Button("Reload Decks") { model.run(.decks) }
                    .buttonStyle(PanelButtonStyle())
            }
        } else {
            VStack(spacing: 14) {
                DueCounts(stats: model.stats)
                Button { model.run(.start) } label: {
                    HStack {
                        Text(model.stats?.total == 0 ? "Review Anyway" : "Start Review")
                        KeyHint("return")
                    }
                }
                .buttonStyle(PanelButtonStyle(prominent: true))
                .keyboardShortcut(.defaultAction)
                .disabled(model.busy || model.selectedDeck.isEmpty)
            }
        }
    }

    private func reviewing(_ card: Card) -> some View {
        VStack(spacing: 12) {
            CardFace(card: card, revealed: model.revealed)

            if model.revealed {
                HStack(spacing: 6) {
                    ForEach(Array(card.ratings.enumerated()), id: \.offset) { index, rating in
                        Button { model.run(.grade, ease: index + 1) } label: {
                            RatingLabel(rating: rating, key: index + 1)
                        }
                        .buttonStyle(RatingButtonStyle(tint: rating.tint))
                        .keyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: [])
                        .disabled(model.busy)
                    }
                }
            } else {
                Button { model.run(.reveal) } label: {
                    HStack {
                        Text("Show Answer")
                        KeyHint("space")
                    }
                }
                .buttonStyle(PanelButtonStyle(prominent: true))
                .keyboardShortcut(.space, modifiers: [])
                .disabled(model.busy)
            }
        }
    }

    private func failure(_ error: ReviewError) -> some View {
        let title = switch error {
        case .connection, .refused: "Can't reach Anki"
        case .addonMissing: "AnkiConnect needed"
        case .grade: "Check Anki"
        case .changed: "Card changed"
        default: "Something went wrong"
        }
        return StatusView(symbol: error.isUnreachable ? "antenna.radiowaves.left.and.right.slash" : "exclamationmark.triangle.fill",
                          tint: error == .grade || error == .changed ? .orange : .red,
                          title: title, message: error.message) {
            VStack(spacing: 6) {
                if error.isUnreachable {
                    Button("Start Anki in Background") { model.run(.launch) }
                        .buttonStyle(PanelButtonStyle(prominent: true))
                        .keyboardShortcut(.defaultAction)
                } else if error == .changed || error == .grade {
                    Button("Restart Deck") { model.run(.start) }
                        .buttonStyle(PanelButtonStyle(prominent: true))
                        .keyboardShortcut(.defaultAction)
                }
                HStack(spacing: 6) {
                    Button("Retry") { model.run(.decks) }
                    Button("Open Anki") { Self.openAnki() }
                }
                .buttonStyle(PanelButtonStyle())
            }
            .disabled(model.busy)
        }
    }

    // MARK: Helpers

    /// "French::Vocabulary" → "French › Vocabulary"
    static func display(_ deck: String) -> String {
        deck.replacingOccurrences(of: "::", with: " › ")
    }

    static func openAnki() {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: AnkiLauncher.bundleID) else { return }
        NSWorkspace.shared.openApplication(at: url, configuration: .init())
    }
}

// MARK: - Components

private struct CardFace: View {
    let card: Card
    let revealed: Bool
    private let media = "Open this card in Anki to see its full content."

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Text(card.front.isEmpty ? media : card.front)
                    .font(.system(size: card.front.count <= 6 ? 44 : card.front.count <= 40 ? 22 : 17,
                                  weight: .semibold))
                if revealed {
                    Rectangle()
                        .fill(.separator)
                        .frame(height: 1)
                        .padding(.horizontal, 24)
                    Text(card.back.isEmpty ? media : card.back)
                        .font(.system(size: card.back.count <= 40 ? 17 : 15))
                        .foregroundStyle(.primary.opacity(0.85))
                }
            }
            .multilineTextAlignment(.center)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 18)
            .padding(.vertical, 22)
            .frame(minHeight: 150)
        }
        .frame(maxHeight: 360)
        .fixedSize(horizontal: false, vertical: true)
        .background(.background, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.separator))
        .shadow(color: .black.opacity(0.06), radius: 3, y: 1)
        .id(card.id)
    }
}

private struct StatusView<Actions: View>: View {
    let symbol: String
    let tint: Color
    let title: String
    let message: String
    @ViewBuilder let actions: Actions

    init(symbol: String, tint: Color, title: String, message: String, @ViewBuilder actions: () -> Actions) {
        self.symbol = symbol
        self.tint = tint
        self.title = title
        self.message = message
        self.actions = actions()
    }

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.system(size: 30))
                    .foregroundStyle(tint)
                Text(title)
                    .font(.headline)
                    .lineLimit(2)
                Text(message)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .multilineTextAlignment(.center)
            .padding(.top, 10)
            .padding(.horizontal, 8)
            actions
        }
    }
}

private struct DueCounts: View {
    let stats: DeckStats?

    var body: some View {
        HStack(spacing: 0) {
            count(stats?.new, "New", .blue)
            Divider().frame(height: 34)
            count(stats?.learn, "Learning", .red)
            Divider().frame(height: 34)
            count(stats?.review, "Due", .green)
        }
        .padding(.vertical, 14)
        .background(.background, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.separator))
    }

    private func count(_ value: Int?, _ label: String, _ tint: Color) -> some View {
        VStack(spacing: 3) {
            Text(value.map(String.init) ?? "–")
                .font(.system(size: 26, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(value == nil || value == 0 ? Color.secondary : tint)
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

/// Full-width panel button that looks the same whether or not the popup is key.
private struct PanelButtonStyle: ButtonStyle {
    var prominent = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: prominent ? .semibold : .regular))
            .foregroundStyle(prominent ? Color.white : Color.primary)
            .frame(maxWidth: .infinity, minHeight: 32)
            .background(prominent ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.quaternary),
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .opacity(configuration.isPressed ? 0.75 : 1)
            .contentShape(Rectangle())
    }
}

private struct KeyHint: View {
    let key: String
    init(_ key: String) { self.key = key }

    var body: some View {
        Text(key)
            .font(.system(size: 10, weight: .medium).monospaced())
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background(.primary.opacity(0.12), in: RoundedRectangle(cornerRadius: 4))
            .opacity(0.75)
    }
}

private struct RatingLabel: View {
    let rating: Rating
    let key: Int

    var body: some View {
        VStack(spacing: 2) {
            Text(rating.label).fontWeight(.semibold)
            Text("\(key)")
                .font(.system(size: 10, weight: .medium).monospaced())
                .opacity(0.6)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct RatingButtonStyle: ButtonStyle {
    let tint: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(tint)
            .padding(.vertical, 7)
            .background(tint.opacity(configuration.isPressed ? 0.28 : 0.14),
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(tint.opacity(0.25)))
            .contentShape(Rectangle())
    }
}

private extension Rating {
    var tint: Color {
        switch self {
        case .again: .red
        case .hard: .orange
        case .good: .green
        case .easy: .blue
        }
    }
}
