import AnkiReviewCore
import AppKit
import SwiftUI

@main
struct AnkiReviewApp: App {
    private let model = ReviewModel()

    var body: some Scene {
        MenuBarExtra("Anki Review", systemImage: "rectangle.stack") {
            ReviewView(model: model)
        }
        .menuBarExtraStyle(.window)
    }
}

struct ReviewView: View {
    let model: ReviewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            if model.choosingDeck, !model.decks.isEmpty { deckList }
            if let notice = model.notice {
                Text(notice.text)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let card = model.card { cardView(card) }
            controls
            Divider()
            footer
        }
        .padding(16)
        .frame(width: 360)
        .onAppear { model.popupOpened() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            model.popupOpened()
        }
        .onExitCommand {
            if model.choosingDeck { model.choosingDeck = false } else { NSApp.keyWindow?.close() }
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "rectangle.stack")
                .font(.title2)
            VStack(alignment: .leading, spacing: 2) {
                Text("Anki Review").font(.headline)
                if !model.selectedDeck.isEmpty {
                    Text(model.selectedDeck).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer()
            if model.busy {
                ProgressView().controlSize(.small)
                Text(model.action == .launch ? "Starting Anki…" : "Working…")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var deckList: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("DECK").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(model.decks, id: \.self) { deck in
                        Button { model.pick(deck) } label: {
                            HStack {
                                Text(deck).lineLimit(1)
                                Spacer()
                                if deck == model.selectedDeck { Image(systemName: "checkmark") }
                            }
                            .padding(.horizontal, 8).padding(.vertical, 5)
                            .contentShape(Rectangle())
                            .background(deck == model.selectedDeck ? Color.accentColor.opacity(0.15) : .clear,
                                        in: RoundedRectangle(cornerRadius: 6))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(maxHeight: 240)
        }
    }

    private func cardView(_ card: Card) -> some View {
        let media = "Open this card in Anki to see its full content."
        return ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text(card.front.isEmpty ? media : card.front)
                    .font(.body.weight(.semibold))
                if model.revealed {
                    Divider()
                    Text(card.back.isEmpty ? media : card.back)
                }
            }
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
        }
        .frame(maxHeight: 340)
        .fixedSize(horizontal: false, vertical: true)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
        .id(card.id)
    }

    @ViewBuilder private var controls: some View {
        let wide = { (label: String) in Text(label).frame(maxWidth: .infinity) }

        if model.card == nil, !model.choosingDeck, !model.selectedDeck.isEmpty, !model.unreachable {
            Button { model.run(.start) } label: { wide("Review") }
                .keyboardShortcut(.defaultAction)
                .disabled(model.busy)
        }

        if let card = model.card {
            if !model.revealed {
                Button { model.run(.reveal) } label: { wide("Show answer") }
                    .keyboardShortcut(.space, modifiers: [])
                    .disabled(model.busy)
            } else {
                HStack(spacing: 8) {
                    ForEach(Array(card.ratings.enumerated()), id: \.offset) { index, rating in
                        Button { model.run(.grade, ease: index + 1) } label: { wide(rating.label) }
                            .keyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: [])
                            .help("Press \(index + 1)")
                            .disabled(model.busy)
                    }
                }
            }
        }

        if model.unreachable {
            Button { model.run(.launch) } label: { wide("Start in background") }
                .disabled(model.busy)
        }

        if model.choosingDeck || model.card != nil || model.decks.count > 1 {
            Button {
                if model.choosingDeck { model.choosingDeck = false } else { model.chooseDeck() }
            } label: { wide(model.choosingDeck ? "Back" : "Change deck") }
                .disabled(model.busy)
        }

        if model.card == nil, model.notice != nil || model.decks.isEmpty, !model.busy {
            Button { model.run(.decks) } label: { wide("Reload decks") }
        }
    }

    private var footer: some View {
        HStack {
            Button("Open Anki") {
                if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: AnkiLauncher.bundleID) {
                    NSWorkspace.shared.openApplication(at: url, configuration: .init())
                }
            }
            Spacer()
            Button("Quit") { NSApp.terminate(nil) }
                .keyboardShortcut("q")
        }
        .buttonStyle(.link)
        .font(.caption)
    }
}
