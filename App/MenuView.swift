import SwiftUI

struct Theme {
    let name: String
    let top: Color
    let bottom: Color

    var gradient: LinearGradient {
        LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom)
    }

    static let all = [
        Theme(name: "Blue", top: Color(red: 0.27, green: 0.38, blue: 0.70), bottom: Color(red: 0.18, green: 0.25, blue: 0.52)),
        Theme(name: "Night", top: Color(red: 0.13, green: 0.15, blue: 0.32), bottom: Color(red: 0.05, green: 0.06, blue: 0.14)),
        Theme(name: "Purple", top: Color(red: 0.45, green: 0.27, blue: 0.68), bottom: Color(red: 0.22, green: 0.13, blue: 0.42)),
        Theme(name: "Forest", top: Color(red: 0.14, green: 0.45, blue: 0.40), bottom: Color(red: 0.06, green: 0.22, blue: 0.24)),
        Theme(name: "Sunset", top: Color(red: 0.75, green: 0.33, blue: 0.38), bottom: Color(red: 0.32, green: 0.14, blue: 0.36)),
    ]

    static func at(_ index: Int) -> Theme { all.indices.contains(index) ? all[index] : all[0] }
}

/// Slides in from the left when you swipe right.
struct MenuView: View {
    @ObservedObject var store: GameStore
    @Binding var isOpen: Bool
    @Binding var theme: Int

    var body: some View {
        ZStack(alignment: .leading) {
            if isOpen {
                Color.black.opacity(0.5).ignoresSafeArea()
                    .onTapGesture { close() }
                    .transition(.opacity)
                panel.transition(.move(edge: .leading))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: 20) {
            logo

            row(store.autoPlay ? "Stop auto play" : "Auto play",
                icon: store.autoPlay ? "stop.fill" : "play.fill") {
                store.setAutoPlay(!store.autoPlay)
            }
            row("New game", icon: "arrow.counterclockwise") { store.restart() }

            Text("Background").font(.system(.headline, design: .rounded))
            HStack(spacing: 10) {
                ForEach(Theme.all.indices, id: \.self) { index in
                    Button { theme = index } label: {
                        Circle().fill(Theme.all[index].gradient)
                            .frame(width: 38, height: 38)
                            .overlay(Circle().stroke(Color.white.opacity(theme == index ? 1 : 0.3),
                                                     lineWidth: theme == index ? 3 : 1))
                    }
                    .accessibilityLabel(Theme.all[index].name)
                }
            }

            Spacer()

            VStack(alignment: .leading, spacing: 4) {
                Text("Credits").font(.system(.headline, design: .rounded))
                Text("Inspired by Block Blast! by Hungry Studio. This is a fan-made game, not affiliated with or endorsed by them.")
                    .font(.system(.footnote, design: .rounded))
                    .foregroundColor(.white.opacity(0.7))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .foregroundColor(.white)
        .padding(20)
        .frame(width: 290, alignment: .leading)
        .frame(maxHeight: .infinity)
        .background(Color(red: 0.10, green: 0.12, blue: 0.26).ignoresSafeArea())
    }

    private var logo: some View {
        VStack(alignment: .leading, spacing: -6) {
            ForEach(["BLOCK", "BUST"], id: \.self) { word in
                HStack(spacing: 1) {
                    ForEach(Array(word.enumerated()), id: \.offset) { index, letter in
                        Text(String(letter)).foregroundColor(blockColors[(index + word.count) % blockColors.count])
                    }
                }
            }
        }
        .font(.system(size: 46, weight: .black, design: .rounded))
        .shadow(color: .black.opacity(0.5), radius: 0, y: 3)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Block Bust")
    }

    private func row(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button { action(); close() } label: {
            Label(title, systemImage: icon)
                .font(.system(.title3, design: .rounded).bold())
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 14).fill(Color.white.opacity(0.12)))
        }
    }

    private func close() {
        withAnimation(.easeOut(duration: 0.25)) { isOpen = false }
    }
}
