import AnkiReviewCore
import AppKit
import SwiftUI

struct ReviewView: View {
    let model: ReviewModel

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 16)
                .padding(.top, 13)
                .padding(.bottom, 11)
            Rectangle().fill(Theme.hairline).frame(height: 1)
            content
                .padding(16)
                .animation(.spring(response: 0.38, dampingFraction: 0.86), value: model.revealed)
                .animation(.spring(response: 0.38, dampingFraction: 0.86), value: model.card?.id)
                .animation(.easeOut(duration: 0.2), value: model.notice)
        }
        .frame(width: 384)
        .onAppear { model.popupOpened() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            model.popupOpened()
        }
        .onExitCommand { NSApp.keyWindow?.close() }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 10) {
            BrandMark(size: 24)
            deckMenu
            Spacer(minLength: 8)
            if model.busy {
                ProgressView().controlSize(.small)
            } else if model.card != nil, model.reviewed > 0 {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 9, weight: .bold))
                    Text("\(model.reviewed)")
                        .monospacedDigit()
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.gold)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Theme.gold.opacity(0.12), in: Capsule())
                .help("\(model.reviewed) reviewed this session")
            }
            moreMenu
        }
        .frame(height: 26)
    }

    private var deckMenu: some View {
        Menu {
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
            HStack(spacing: 5) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("DECK")
                        .font(.system(size: 9, weight: .semibold))
                        .tracking(0.8)
                        .foregroundStyle(.tertiary)
                    Text(model.selectedDeck.isEmpty ? "Anki Review" : Self.display(model.selectedDeck))
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.top, 9)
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
            Image(systemName: "ellipsis")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 26, height: 26)
                .background(Theme.well, in: Circle())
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
            StatusView(symbol: "checkmark.seal.fill", tint: Theme.gold, title: "All caught up",
                       message: model.reviewed > 0
                           ? "\(model.reviewed) card\(model.reviewed == 1 ? "" : "s") reviewed. Nicely done."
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
                    HStack(spacing: 8) {
                        Text(model.stats?.total == 0 ? "Review Anyway" : "Start Review")
                        KeyHint("↩", onAccent: true)
                    }
                }
                .buttonStyle(PanelButtonStyle(prominent: true))
                .keyboardShortcut(.defaultAction)
                .disabled(model.busy || model.selectedDeck.isEmpty)
            }
        }
    }

    private func reviewing(_ card: Card) -> some View {
        VStack(spacing: 14) {
            CardFace(card: card, revealed: model.revealed)

            if model.revealed {
                HStack(spacing: 7) {
                    ForEach(Array(card.ratings.enumerated()), id: \.offset) { index, rating in
                        Button {
                            NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
                            model.run(.grade, ease: index + 1)
                        } label: {
                            RatingLabel(rating: rating,
                                        interval: index < card.intervals.count ? card.intervals[index] : nil,
                                        key: index + 1)
                        }
                        .buttonStyle(RatingButtonStyle())
                        .keyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: [])
                        .disabled(model.busy)
                    }
                }
                .transition(.opacity.combined(with: .offset(y: 6)))
            } else {
                Button { model.run(.reveal) } label: {
                    HStack(spacing: 8) {
                        Text("Show Answer")
                        KeyHint("space", onAccent: true)
                    }
                }
                .buttonStyle(PanelButtonStyle(prominent: true))
                .keyboardShortcut(.space, modifiers: [])
                .disabled(model.busy)
                .transition(.opacity)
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
                          tint: error == .grade || error == .changed ? Theme.gold : Theme.learning,
                          title: title, message: error.message) {
            VStack(spacing: 7) {
                if error.isUnreachable {
                    Button("Start Anki in Background") { model.run(.launch) }
                        .buttonStyle(PanelButtonStyle(prominent: true))
                        .keyboardShortcut(.defaultAction)
                } else if error == .changed || error == .grade {
                    Button("Restart Deck") { model.run(.start) }
                        .buttonStyle(PanelButtonStyle(prominent: true))
                        .keyboardShortcut(.defaultAction)
                }
                HStack(spacing: 7) {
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

/// A card in Anki's reviewer style: centred text, question above, answer below a rule.
private struct CardFace: View {
    let card: Card
    let revealed: Bool
    private let media = "Open this card in Anki to see its full content."

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Text(card.front.isEmpty ? media : card.front)
                    .font(.system(size: card.front.count <= 6 ? 46 : card.front.count <= 40 ? 23 : 17,
                                  weight: .semibold))
                    .foregroundStyle(.primary)
                if revealed {
                    VStack(spacing: 16) {
                        Rectangle()
                            .fill(LinearGradient(colors: [.clear, Theme.indigo.opacity(0.35), .clear],
                                                 startPoint: .leading, endPoint: .trailing))
                            .frame(height: 1)
                        Text(card.back.isEmpty ? media : card.back)
                            .font(.system(size: card.back.count <= 40 ? 18 : 15))
                            .foregroundStyle(.primary.opacity(0.82))
                    }
                    .transition(.opacity.combined(with: .offset(y: -4)))
                }
            }
            .multilineTextAlignment(.center)
            .textSelection(.enabled)
            .lineSpacing(2)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 20)
            .padding(.vertical, 26)
            .frame(minHeight: 160)
        }
        .frame(maxHeight: 360)
        .fixedSize(horizontal: false, vertical: true)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.hairline))
        .shadow(color: Theme.midnight.opacity(0.07), radius: 1, y: 1)
        .shadow(color: Theme.midnight.opacity(0.08), radius: 14, y: 8)
        .id(card.id)
        .transition(.asymmetric(insertion: .opacity.combined(with: .offset(x: 14)),
                                removal: .opacity.combined(with: .offset(x: -14))))
    }
}

private struct DueCounts: View {
    let stats: DeckStats?

    var body: some View {
        HStack(spacing: 0) {
            count(stats?.new, "New", Theme.new)
            divider
            count(stats?.learn, "Learning", Theme.learning)
            divider
            count(stats?.review, "Due", Theme.due)
        }
        .padding(.vertical, 18)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.hairline))
        .shadow(color: Theme.midnight.opacity(0.06), radius: 10, y: 5)
    }

    private var divider: some View {
        Rectangle().fill(Theme.hairline).frame(width: 1, height: 38)
    }

    private func count(_ value: Int?, _ label: String, _ tint: Color) -> some View {
        VStack(spacing: 4) {
            Text(value.map(String.init) ?? "–")
                .font(.system(size: 30, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(value == nil || value == 0 ? AnyShapeStyle(.tertiary) : AnyShapeStyle(tint))
                .contentTransition(.numericText())
            Text(label.uppercased())
                .font(.system(size: 10, weight: .semibold))
                .tracking(0.6)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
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
        VStack(spacing: 16) {
            VStack(spacing: 9) {
                Image(systemName: symbol)
                    .font(.system(size: 24, weight: .medium))
                    .foregroundStyle(tint)
                    .frame(width: 54, height: 54)
                    .background(tint.opacity(0.12), in: Circle())
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .lineLimit(2)
                Text(message)
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                    .lineSpacing(1.5)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .multilineTextAlignment(.center)
            .padding(.top, 8)
            .padding(.horizontal, 10)
            actions
        }
    }
}

/// Full-width panel button that looks the same whether or not the popup is key.
private struct PanelButtonStyle: ButtonStyle {
    var prominent = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(prominent ? Color.white : Color.primary)
            .frame(maxWidth: .infinity, minHeight: 36)
            .background {
                if prominent {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(LinearGradient(colors: [Theme.indigo, Theme.indigoDeep], startPoint: .top, endPoint: .bottom))
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(LinearGradient(colors: [.white.opacity(0.28), .clear],
                                                         startPoint: .top, endPoint: .bottom)))
                        .shadow(color: Theme.indigoDeep.opacity(0.35), radius: 6, y: 3)
                } else {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Theme.well)
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.hairline))
                }
            }
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .contentShape(Rectangle())
    }
}

private struct KeyHint: View {
    let key: String
    let onAccent: Bool
    init(_ key: String, onAccent: Bool = false) {
        self.key = key
        self.onAccent = onAccent
    }

    var body: some View {
        Text(key)
            .font(.system(size: 10, weight: .semibold).monospaced())
            .padding(.horizontal, 5)
            .padding(.vertical, 1.5)
            .background(onAccent ? AnyShapeStyle(.white.opacity(0.18)) : AnyShapeStyle(.primary.opacity(0.08)),
                        in: RoundedRectangle(cornerRadius: 4, style: .continuous))
            .opacity(0.85)
    }
}

/// Anki's answer button: interval on top, coloured label, plus the key that triggers it.
private struct RatingLabel: View {
    let rating: Rating
    let interval: String?
    let key: Int

    var body: some View {
        VStack(spacing: 3) {
            Text(interval ?? " ")
                .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                .foregroundStyle(.secondary)
            Text(rating.label)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(rating.tint)
        }
        .frame(maxWidth: .infinity)
        .overlay(alignment: .topTrailing) {
            Text("\(key)")
                .font(.system(size: 9, weight: .semibold).monospaced())
                .foregroundStyle(.tertiary)
                .offset(x: -6, y: -3)
        }
    }
}

private struct RatingButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.vertical, 9)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(Theme.hairline))
            .shadow(color: Theme.midnight.opacity(configuration.isPressed ? 0.02 : 0.07), radius: 4, y: 2)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
            .contentShape(Rectangle())
    }
}

private extension Rating {
    /// Anki's colours for each answer.
    var tint: Color {
        switch self {
        case .again: Theme.learning
        case .hard: .secondary
        case .good: Theme.due
        case .easy: Theme.new
        }
    }
}
