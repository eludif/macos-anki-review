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
