import AnkiReviewCore
import AppKit
import SwiftUI

struct ReviewView: View {
    let model: ReviewModel

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 16)
                .frame(height: 50)
            Rectangle().fill(Theme.line).frame(height: 1)
            content
                .padding(14)
                .animation(.spring(response: 0.32, dampingFraction: 0.88), value: model.revealed)
                .animation(.spring(response: 0.32, dampingFraction: 0.88), value: model.card?.id)
                .animation(.easeOut(duration: 0.18), value: model.notice)
        }
        .frame(width: 372)
        .background(Theme.panel)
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
            } else if model.card != nil, let stats = model.stats {
                AnkiCounts(stats: stats)
            }
            moreMenu
        }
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
                DeckName(deck: model.selectedDeck)
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(Theme.faint)
            }
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .disabled(model.busy || model.decks.isEmpty)
        .help("Choose a deck")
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
                .foregroundStyle(Theme.muted)
                .frame(width: 26, height: 26)
                .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("More")
    }

    // MARK: Content

    @ViewBuilder private var content: some View {
        if let card = model.card {
            reviewing(card)
        } else if case .error(let error) = model.notice {
            failure(error)
        } else if model.notice == .done {
            VStack(spacing: 12) {
                StatusCard(symbol: "checkmark", tint: Theme.due, title: "All caught up",
                           message: model.reviewed > 0
                               ? "\(model.reviewed) card\(model.reviewed == 1 ? "" : "s") reviewed. Anki will bring the next ones back when they're due."
                               : "Nothing left in this deck for now.")
                Button("Check Again") { model.run(.start) }
                    .buttonStyle(PanelButtonStyle())
            }
        } else if model.notice == .empty || (model.decks.isEmpty && !model.busy) {
            VStack(spacing: 12) {
                StatusCard(symbol: "tray", tint: Theme.muted, title: "No decks yet",
                           message: "Open a profile in Anki, then reload.")
                Button("Reload Decks") { model.run(.decks) }
                    .buttonStyle(PanelButtonStyle(prominent: true))
            }
        } else {
            VStack(spacing: 12) {
                DueToday(stats: model.stats)
                Button { model.run(.start) } label: {
                    HStack(spacing: 8) {
                        Text("Start Review")
                        KeyCap("return")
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
                        Button {
                            NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
                            model.run(.grade, ease: index + 1)
                        } label: {
                            VStack(spacing: 2) {
                                Text(index < card.intervals.count ? card.intervals[index] : " ")
                                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                    .foregroundStyle(Theme.faint)
                                Text(rating.label)
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundStyle(rating.tint)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(TileButtonStyle())
                        .keyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: [])
                        .help("\(rating.label) (\(index + 1))")
                        .disabled(model.busy)
                    }
                }
                .transition(.opacity.combined(with: .offset(y: 4)))
            } else {
                Button { model.run(.reveal) } label: {
                    HStack(spacing: 8) {
                        Text("Show Answer")
                        KeyCap("space")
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
        case .connection, .refused: "Anki isn't reachable"
        case .addonMissing: "AnkiConnect isn't installed"
        case .grade: "Check the last rating in Anki"
        case .changed: "The card changed in Anki"
        default: "Anki sent an unexpected reply"
        }
        let caution = error == .grade || error == .changed
        return VStack(spacing: 12) {
            StatusCard(symbol: caution ? "exclamationmark.triangle" : "bolt.horizontal",
                       tint: caution ? Theme.amber : Theme.learning,
                       title: title, message: error.message)
            if error.isUnreachable {
                Button("Start Anki in Background") { model.run(.launch) }
                    .buttonStyle(PanelButtonStyle(prominent: true))
                    .keyboardShortcut(.defaultAction)
            } else if caution {
                Button("Restart Deck") { model.run(.start) }
                    .buttonStyle(PanelButtonStyle(prominent: true))
                    .keyboardShortcut(.defaultAction)
            }
            HStack(spacing: 6) {
                Button("Try Again") { model.run(.decks) }
                Button("Open Anki") { Self.openAnki() }
            }
            .buttonStyle(PanelButtonStyle())
        }
        .disabled(model.busy)
    }

    // MARK: Helpers

    static func display(_ deck: String) -> String {
        deck.replacingOccurrences(of: "::", with: " › ")
    }

    static func openAnki() {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: AnkiLauncher.bundleID) else { return }
        NSWorkspace.shared.openApplication(at: url, configuration: .init())
    }
}

// MARK: - Components

/// "Spanish › Verbs" with a quieter separator.
private struct DeckName: View {
    let deck: String

    var body: some View {
        let parts = deck.isEmpty ? ["Anki Review"] : deck.components(separatedBy: "::")
        parts.enumerated().reduce(Text("")) { text, item in
            item.offset == 0
                ? text + Text(item.element)
                : text + Text(" › ").foregroundColor(Theme.faint) + Text(item.element)
        }
        .font(.system(size: 13.5, weight: .semibold))
        .foregroundStyle(Theme.text)
        .lineLimit(1)
        .truncationMode(.middle)
    }
}

/// Today's counts the way Anki's reviewer shows them: new + learning + due.
private struct AnkiCounts: View {
    let stats: DeckStats

    var body: some View {
        HStack(spacing: 3) {
            Text("\(stats.new)").foregroundStyle(Theme.new)
            Text("+").foregroundStyle(Theme.faint).fontWeight(.regular)
            Text("\(stats.learn)").foregroundStyle(Theme.learning)
            Text("+").foregroundStyle(Theme.faint).fontWeight(.regular)
            Text("\(stats.review)").foregroundStyle(Theme.due)
        }
        .font(.system(size: 13.5, weight: .semibold))
        .monospacedDigit()
        .contentTransition(.numericText())
        .animation(.snappy, value: stats)
        .help("\(stats.new) new, \(stats.learn) learning, \(stats.review) due")
    }
}

/// Before a session: today's three counts, large, in Anki's colours.
private struct DueToday: View {
    let stats: DeckStats?

    var body: some View {
        HStack(spacing: 0) {
            count(stats?.new, "New", Theme.new)
            Rectangle().fill(Theme.line).frame(width: 1, height: 40)
            count(stats?.learn, "Learning", Theme.learning)
            Rectangle().fill(Theme.line).frame(width: 1, height: 40)
            count(stats?.review, "Due", Theme.due)
        }
        .padding(.vertical, 22)
        .cardSurface()
    }

    private func count(_ value: Int?, _ label: String, _ tint: Color) -> some View {
        VStack(spacing: 4) {
            Text(value.map(String.init) ?? "–")
                .font(.system(size: 30, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(value == nil || value == 0 ? Theme.faint : tint)
                .contentTransition(.numericText())
            Text(label)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.muted)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct CardFace: View {
    let card: Card
    let revealed: Bool
    private let media = "This card needs Anki to show its images or audio. Choose Open Anki from the ••• menu."

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Text(card.front.isEmpty ? media : card.front)
                    .font(.system(size: card.front.count <= 6 ? 46 : card.front.count <= 40 ? 23 : 17, weight: .semibold))
                    .tracking(card.front.count <= 6 ? -1 : -0.3)
                    .foregroundStyle(Theme.text)
                if revealed {
                    VStack(spacing: 14) {
                        Rectangle().fill(Theme.line).frame(height: 1)
                        Text(card.back.isEmpty ? media : card.back)
                            .font(.system(size: card.back.count <= 40 ? 16.5 : 14.5))
                            .foregroundStyle(Theme.text.opacity(0.78))
                    }
                    .transition(.opacity.combined(with: .offset(y: -3)))
                }
            }
            .multilineTextAlignment(.center)
            .lineSpacing(2.5)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 22)
            .padding(.vertical, 28)
            .frame(minHeight: 190)
        }
        .frame(maxHeight: 360)
        .fixedSize(horizontal: false, vertical: true)
        .cardSurface()
        .id(card.id)
        .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 8)),
                                removal: .opacity.combined(with: .offset(y: -8))))
    }
}

private struct StatusCard: View {
    let symbol: String
    let tint: Color
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 40, height: 40)
                .background(tint.opacity(0.13), in: Circle())
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.text)
            Text(message)
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.muted)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 20)
        .padding(.vertical, 24)
        .cardSurface()
    }
}

/// White-on-dark (or black-on-light) for the main action; quiet tile for the rest.
private struct PanelButtonStyle: ButtonStyle {
    var prominent = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13.5, weight: prominent ? .semibold : .medium))
            .foregroundStyle(prominent ? Theme.onPrimary : Theme.text)
            .frame(maxWidth: .infinity, minHeight: 38)
            .background(prominent ? Theme.primary : Theme.tile, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(prominent ? .clear : Theme.line))
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .contentShape(Rectangle())
    }
}

private struct TileButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.vertical, 8)
            .background(Theme.tile, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.line))
            .brightness(configuration.isPressed ? 0.05 : 0)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .contentShape(Rectangle())
    }
}

private struct KeyCap: View {
    let key: String
    init(_ key: String) { self.key = key }

    var body: some View {
        Text(key)
            .font(.system(size: 10, weight: .medium, design: .monospaced))
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(Theme.onPrimary.opacity(0.08), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(Theme.onPrimary.opacity(0.2)))
    }
}

private extension Rating {
    /// Anki's colours for each answer.
    var tint: Color {
        switch self {
        case .again: Theme.learning
        case .hard: Theme.muted
        case .good: Theme.due
        case .easy: Theme.new
        }
    }
}
