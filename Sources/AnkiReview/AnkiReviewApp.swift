import SwiftUI

@main
struct AnkiReviewApp: App {
    private let model = ReviewModel()

    var body: some Scene {
        MenuBarExtra {
            ReviewView(model: model)
        } label: {
            Image(nsImage: Theme.menuBarIcon)
        }
        .menuBarExtraStyle(.window)
    }
}
