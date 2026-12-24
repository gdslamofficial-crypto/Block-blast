import SwiftUI

@main
struct BlockPuzzleApp: App {
    var body: some Scene {
        WindowGroup {
            GameView().preferredColorScheme(.dark)
        }
    }
}
