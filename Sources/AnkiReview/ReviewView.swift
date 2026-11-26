import AnkiReviewCore
import AppKit
import SwiftUI

struct ReviewView: View {
    let model: ReviewModel

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 14)
                .frame(height: 44)
            Rectangle().fill(Theme.edge).frame(height: 1)
            content
                .padding(14)
                .animation(.spring(response: 0.34, dampingFraction: 0.88), value: model.revealed)
                .animation(.spring(response: 0.34, dampingFraction: 0.88), value: model.card?.id)
                .animation(.easeOut(duration: 0.18), value: model.notice)
        }
        .frame(width: 372)
        .background(Theme.desk)
        .onAppear { model.popupOpened() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            model.popupOpened()
        }
        .onExitCommand { NSApp.keyWindow?.close() }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 9) {
            BrandMark(size: 20)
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
            HStack(spacing: 4) {
                Text(model.selectedDeck.isEmpty ? "Anki Review" : Self.display(model.selectedDeck))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(Theme.graphite)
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
            Button("Reload decks") { model.run(.decks) }
                .disabled(model.busy)
            Button("Open Anki") { Self.openAnki() }
            Divider()
            Button("Quit Anki Review") { NSApp.terminate(nil) }
                .keyboardShortcut("q")
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.graphite)
                .frame(width: 24, height: 24)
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
            finished
        } else if model.notice == .empty || (model.decks.isEmpty && !model.busy) {
            VStack(spacing: 12) {
                NoteCard(title: "No decks yet") {
                    NoteLine("Open a profile in Anki, then reload.")
                }
                Button("Reload decks") { model.run(.decks) }
                    .buttonStyle(InkButtonStyle(prominent: true))
            }
        } else {
            ready
        }
    }

    private var ready: some View {
        VStack(spacing: 12) {
            NoteCard(title: model.selectedDeck.isEmpty ? "Loading decks" : Self.display(model.selectedDeck),
                     stacked: true) {
                NoteLine(count: model.stats?.new, " new", tint: Theme.new)
                NoteLine(count: model.stats?.learn, " learning", tint: Theme.marginRed)
                NoteLine(count: model.stats?.review, " due today", tint: Theme.recallGreen)
            }
            Button { model.run(.start) } label: {
                HStack(spacing: 8) {
                    Text("Start review")
                    KeyCap("return")
                }
            }
            .buttonStyle(InkButtonStyle(prominent: true))
            .keyboardShortcut(.defaultAction)
            .disabled(model.busy || model.selectedDeck.isEmpty)
        }
    }

    private var finished: some View {
        VStack(spacing: 12) {
            NoteCard(title: "Done for now", titleTint: Theme.recallGreen, stacked: true) {
                if model.reviewed > 0 {
                    NoteLine("\(model.reviewed) card\(model.reviewed == 1 ? "" : "s") reviewed this session.")
                }
                NoteLine("Anki will bring the next ones back")
                NoteLine("when they're due.")
            }
            Button("Check for more") { model.run(.start) }
                .buttonStyle(InkButtonStyle())
        }
    }

    private func reviewing(_ card: Card) -> some View {
        VStack(spacing: 12) {
            CardFace(card: card, revealed: model.revealed)

            if model.revealed {
                AnswerBar(card: card, disabled: model.busy) { ease in
                    NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
                    model.run(.grade, ease: ease)
                }
                .transition(.opacity)
            } else {
                Button { model.run(.reveal) } label: {
                    HStack(spacing: 8) {
                        Text("Show answer")
                        KeyCap("space")
                    }
                }
                .buttonStyle(InkButtonStyle(prominent: true))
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
        return VStack(spacing: 12) {
            NoteCard(title: title, titleTint: Theme.marginRed, ruled: false) {
                Text(error.message)
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.graphite)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
            }
            if error.isUnreachable {
                Button("Start Anki in the background") { model.run(.launch) }
                    .buttonStyle(InkButtonStyle(prominent: true))
                    .keyboardShortcut(.defaultAction)
            } else if error == .changed || error == .grade {
                Button("Restart deck") { model.run(.start) }
                    .buttonStyle(InkButtonStyle(prominent: true))
                    .keyboardShortcut(.defaultAction)
            }
            HStack(spacing: 8) {
                Button("Try again") { model.run(.decks) }
                Button("Open Anki") { Self.openAnki() }
            }
            .buttonStyle(InkButtonStyle())
        }
        .disabled(model.busy)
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

/// Today's counts the way Anki's reviewer shows them: new + learning + due.
private struct AnkiCounts: View {
    let stats: DeckStats

    var body: some View {
        HStack(spacing: 3) {
            Text("\(stats.new)").foregroundStyle(Theme.new)
            Text("+").foregroundStyle(Theme.graphite.opacity(0.6))
            Text("\(stats.learn)").foregroundStyle(Theme.marginRed)
            Text("+").foregroundStyle(Theme.graphite.opacity(0.6))
            Text("\(stats.review)").foregroundStyle(Theme.recallGreen)
        }
        .font(.system(size: 13, weight: .semibold))
        .monospacedDigit()
        .contentTransition(.numericText())
        .animation(.snappy, value: stats)
        .help("\(stats.new) new, \(stats.learn) learning, \(stats.review) due")
    }
}

/// The review card: Anki's centred question and answer, on index-card stock.
private struct CardFace: View {
    let card: Card
    let revealed: Bool
    private let media = "This card needs Anki to show its images or audio. Use Open Anki from the menu."

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Text(card.front.isEmpty ? media : card.front)
                    .font(Theme.cardFont(card.front.count <= 6 ? 44 : card.front.count <= 40 ? 23 : 17, bold: true))
                    .foregroundStyle(Theme.ink)
                if revealed {
                    Text(card.back.isEmpty ? media : card.back)
                        .font(Theme.cardFont(card.back.count <= 40 ? 19 : 16))
                        .foregroundStyle(Theme.ink.opacity(0.82))
                        .transition(.opacity.combined(with: .offset(y: -3)))
                }
            }
            .multilineTextAlignment(.center)
            .lineSpacing(3)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 22)
            .padding(.top, 42)
            .padding(.bottom, 26)
            .frame(minHeight: 176)
        }
        .frame(maxHeight: 360)
        .fixedSize(horizontal: false, vertical: true)
        .background(IndexCardBackground(headerInset: 24, ruled: false))
        .id(card.id)
        .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 8)),
                                removal: .opacity.combined(with: .offset(y: -8))))
    }
}

/// A note written on an index card: a title above the red rule, lines below it.
private struct NoteCard<Lines: View>: View {
    let title: String
    var titleTint: Color = Theme.ink
    var stacked = false
    var ruled = true
    @ViewBuilder let lines: Lines

    init(title: String, titleTint: Color = Theme.ink, stacked: Bool = false, ruled: Bool = true,
         @ViewBuilder lines: () -> Lines) {
        self.title = title
        self.titleTint = titleTint
        self.stacked = stacked
        self.ruled = ruled
        self.lines = lines()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(Theme.cardFont(17, bold: true))
                .foregroundStyle(titleTint)
                .lineLimit(2)
                .frame(height: 38, alignment: .center)
            lines
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 18)
        .padding(.bottom, 16)
        .background(IndexCardBackground(headerInset: 38, lineSpacing: 26, ruled: ruled))
        .background {
            if stacked {
                // The rest of the deck, squared up underneath.
                ZStack {
                    stackCard.padding(.horizontal, 14).offset(y: 10)
                    stackCard.padding(.horizontal, 7).offset(y: 5)
                }
            }
        }
        .padding(.bottom, stacked ? 10 : 0)
    }

    private var stackCard: some View {
        RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(Theme.card)
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.edge))
            .shadow(color: Color(hex: 0x1F2A5A).opacity(0.06), radius: 2, y: 1)
    }
}

/// One line of handwriting-height text that sits on the card's ruling.
private struct NoteLine: View {
    private let text: Text

    init(_ string: String) {
        text = Text(string).foregroundColor(Theme.ink)
    }

    init(count: Int?, _ label: String, tint: Color) {
        text = Text(count.map(String.init) ?? "–").foregroundColor(tint).bold()
            + Text(label).foregroundColor(Theme.ink)
    }

    var body: some View {
        text
            .font(Theme.cardFont(16))
            .lineLimit(1)
            .frame(height: 26, alignment: .bottom)
            .padding(.bottom, 3)
    }
}

/// Anki's answer row: interval above each label, as one bar.
private struct AnswerBar: View {
    let card: Card
    let disabled: Bool
    let answer: (Int) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(card.ratings.enumerated()), id: \.offset) { index, rating in
                if index > 0 {
                    Rectangle().fill(Theme.edge).frame(width: 1).padding(.vertical, 8)
                }
                Button { answer(index + 1) } label: {
                    VStack(spacing: 2) {
                        Text(index < card.intervals.count ? card.intervals[index] : " ")
                            .font(.system(size: 11).monospacedDigit())
                            .foregroundStyle(Theme.graphite)
                        Text(rating.label)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(rating.tint)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
                }
                .buttonStyle(SegmentStyle())
                .keyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: [])
                .help("\(rating.label) (press \(index + 1))")
            }
        }
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Theme.edge))
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        .disabled(disabled)
    }
}

private struct SegmentStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(Theme.ink.opacity(configuration.isPressed ? 0.08 : 0))
    }
}

/// Solid ink for the one main action; plain card stock for the rest.
private struct InkButtonStyle: ButtonStyle {
    var prominent = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(prominent ? Theme.inkOnFill : Theme.ink)
            .frame(maxWidth: .infinity, minHeight: 34)
            .background(prominent ? Theme.ink : Theme.card, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(prominent ? .clear : Theme.edge))
            .opacity(configuration.isPressed ? 0.82 : 1)
            .contentShape(Rectangle())
    }
}

/// A key on the keyboard, drawn as a keycap.
private struct KeyCap: View {
    let key: String
    init(_ key: String) { self.key = key }

    var body: some View {
        Text(key)
            .font(.system(size: 10, weight: .medium))
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).stroke(lineWidth: 0.8).opacity(0.45))
            .opacity(0.8)
    }
}

private extension Rating {
    /// Anki's colours for each answer.
    var tint: Color {
        switch self {
        case .again: Theme.marginRed
        case .hard: Theme.graphite
        case .good: Theme.recallGreen
        case .easy: Theme.new
        }
    }
}
