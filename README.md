# Anki Review for macOS

Review any Anki deck from the macOS menu bar. Pick a deck, reveal each answer,
and send a rating to Anki Desktop. Anki's reviewer selects the next card and
records your review.

This is the macOS counterpart of
[omarchy-anki-review](https://github.com/eludif/omarchy-anki-review), built as a
native SwiftUI menu bar app.

Choose a deck from the header to see today's new, learning, and due counts.
After revealing the answer, choose **Again**, **Hard**, **Good**, or **Easy**.
Reload Decks, Open Anki, and Quit are in the ⋯ menu.

| Key | Action |
| --- | --- |
| Return | Start reviewing the selected deck |
| Space | Show answer |
| 1–4 | Rate the card (by button position) |
| Esc | Close the popup |
| ⌘Q | Quit |

## Requirements

- macOS 14 Sonoma or later
- Xcode or the Xcode Command Line Tools (to build)
- [Anki Desktop](https://apps.ankiweb.net) with
  [AnkiConnect](https://ankiweb.net/shared/info/2055492159) installed. In Anki,
  use **Tools → Add-ons → Get Add-ons**, enter `2055492159`, and restart Anki
  once to load the add-on. Keep the add-on on its default local address,
  `127.0.0.1:8765`, without an API key.

Website: https://eludif.github.io/macos-anki-review/ (source in `docs/`).

## Install

```sh
curl -fsSL https://raw.githubusercontent.com/eludif/macos-anki-review/main/scripts/install.sh | sh
```

Or download `AnkiReview.zip` from the latest release and drag the app to
Applications.

## Build from source

```sh
./scripts/build-app.sh --install
open ~/Applications/"Anki Review.app"
```

The script builds a release binary, wraps it in `build/Anki Review.app`,
ad-hoc signs it, and with `--install` copies it to `~/Applications`. Use
`--zip` to produce `build/AnkiReview.zip`, the asset a release needs. If Xcode is
installed but its licence has not been accepted, the script falls back to the
Command Line Tools.

The app has no Dock icon. Look for the stacked-cards icon in the menu bar.

To start it at login, open **System Settings → General → Login Items** and add
**Anki Review**.

## Background startup

When AnkiConnect is unreachable, **Start in background** launches Anki hidden,
without taking focus, and waits up to 15 seconds for the deck list. An already
connected Anki session is reused. If Anki is open without a working AnkiConnect
instance, check the add-on in the existing window. Use **Open Anki** in the
⋯ menu to bring Anki to the front, for example to answer a profile prompt.

## Review and sync

Use a single active reviewer session, and switch to Anki Desktop for cards that
depend on images, audio, or custom template behaviour. The popup shows the text
extracted from the question and answer.

To share progress with AnkiDroid or AnkiMobile, sync both apps through the same
AnkiWeb account. After a session, sync Anki Desktop and then the mobile app.
See the [Anki sync manual](https://docs.ankiweb.net/syncing.html).

If the connection drops while a rating is being submitted, check the active
card in Anki Desktop before continuing. Ratings always require an explicit
click or key press. Before every reveal or rating, the app checks that Anki's
active card is still the one on screen.

## Source

- `Sources/AnkiReviewCore/AnkiConnect.swift`: the local AnkiConnect API client
- `Sources/AnkiReviewCore/CardText.swift`: turns card HTML into plain text
- `Sources/AnkiReviewCore/AnkiLauncher.swift`: background launch and diagnostics
- `Sources/AnkiReview/`: the menu bar UI and review state

Run the tests with `swift test`. This needs full Xcode, because the Command Line
Tools do not ship the Swift Testing macros.

## Licence

[MIT](LICENSE)
