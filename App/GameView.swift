import SwiftUI

private let blockColors: [Color] = [
    Color(red: 0.98, green: 0.36, blue: 0.40), Color(red: 1.00, green: 0.62, blue: 0.26),
    Color(red: 0.98, green: 0.82, blue: 0.29), Color(red: 0.36, green: 0.82, blue: 0.50),
    Color(red: 0.28, green: 0.76, blue: 0.92), Color(red: 0.42, green: 0.53, blue: 0.98),
    Color(red: 0.74, green: 0.45, blue: 0.96),
]

private struct Drag: Equatable {
    var slot: Int
    var location: CGPoint
}

/// Where everything sits on screen, so drawing and dropping always agree.
private struct Layout {
    let size: CGSize

    var boardSide: CGFloat { min(size.width - 32, size.height * 0.56) }
    var cell: CGFloat { boardSide / CGFloat(Game.size) }
    var board: CGRect {
        CGRect(x: (size.width - boardSide) / 2, y: 96, width: boardSide, height: boardSide)
    }
    var slotWidth: CGFloat { boardSide / 3 }
    var trayCell: CGFloat { slotWidth * 0.86 / 5 }

    func slotCenter(_ slot: Int) -> CGPoint {
        CGPoint(x: board.minX + slotWidth * (CGFloat(slot) + 0.5),
                y: board.maxY + 24 + slotWidth / 2)
    }

    /// The dragged piece floats above the finger so it stays visible.
    func dragCenter(_ piece: Piece, at finger: CGPoint) -> CGPoint {
        CGPoint(x: finger.x, y: finger.y - 48 - CGFloat(piece.rows) * cell / 2)
    }

    func target(_ piece: Piece, at finger: CGPoint) -> Cell {
        let center = dragCenter(piece, at: finger)
        let x = center.x - CGFloat(piece.cols) * cell / 2 - board.minX
        let y = center.y - CGFloat(piece.rows) * cell / 2 - board.minY
        return Cell(row: Int((y / cell).rounded()), col: Int((x / cell).rounded()))
    }
}

struct GameView: View {
    @StateObject private var store = GameStore()
    @GestureState private var drag: Drag?
    @State private var confirmRestart = false

    var body: some View {
        GeometryReader { geo in
            let layout = Layout(size: geo.size)
            ZStack(alignment: .topLeading) {
                header
                    .frame(width: layout.boardSide, height: 72)
                    .position(x: geo.size.width / 2, y: 44)

                board(layout)
                    .frame(width: layout.boardSide, height: layout.boardSide)
                    .position(x: layout.board.midX, y: layout.board.midY)

                ForEach(0..<3, id: \.self) { slot in trayPiece(slot, layout) }

                if let drag = drag, let piece = store.game.tray[drag.slot] {
                    PieceView(piece: piece, cell: layout.cell)
                        .position(layout.dragCenter(piece, at: drag.location))
                        .allowsHitTesting(false)
                }

                if store.game.isOver { gameOver }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .coordinateSpace(name: "game")
        }
        .background(
            LinearGradient(colors: [Color(red: 0.13, green: 0.15, blue: 0.32),
                                    Color(red: 0.07, green: 0.08, blue: 0.18)],
                           startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .alert("Start a new game?", isPresented: $confirmRestart) {
            Button("New game", role: .destructive) { store.restart() }
            Button("Cancel", role: .cancel) {}
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 0) {
                Text("\(store.game.score)")
                    .font(.system(size: 40, weight: .heavy, design: .rounded))
                    .accessibilityIdentifier("score")
                Text("Best \(store.best)")
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundColor(.white.opacity(0.65))
            }
            Spacer()
            if store.game.combo > 1 {
                Text("Combo ×\(store.game.combo)")
                    .font(.system(.headline, design: .rounded))
                    .foregroundColor(blockColors[2])
            }
            Button { confirmRestart = true } label: {
                Image(systemName: "arrow.counterclockwise")
                    .font(.title3.bold())
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Color.white.opacity(0.1)))
            }
            .accessibilityLabel("New game")
        }
        .foregroundColor(.white)
    }

    private func board(_ layout: Layout) -> some View {
        let preview = previewSquares(layout)
        return ZStack {
            RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.35)).padding(-5)
            ForEach(0..<(Game.size * Game.size), id: \.self) { square in
                ZStack {
                    RoundedRectangle(cornerRadius: layout.cell * 0.16)
                        .fill(Color.white.opacity(0.06)).padding(1)
                    if let color = store.game.board[square] {
                        BlockView(color: color, cell: layout.cell)
                    } else if let color = preview[square] {
                        BlockView(color: color, cell: layout.cell).opacity(0.4)
                    }
                    if store.flash.contains(square) {
                        RoundedRectangle(cornerRadius: layout.cell * 0.16)
                            .fill(Color.white).opacity(store.flashOpacity)
                    }
                }
                .frame(width: layout.cell, height: layout.cell)
                .position(x: (CGFloat(square % Game.size) + 0.5) * layout.cell,
                          y: (CGFloat(square / Game.size) + 0.5) * layout.cell)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("board")
        .accessibilityLabel("Board")
    }

    private func previewSquares(_ layout: Layout) -> [Int: Int] {
        guard let drag = drag, let piece = store.game.tray[drag.slot] else { return [:] }
        let target = layout.target(piece, at: drag.location)
        guard store.game.canPlace(piece, row: target.row, col: target.col) else { return [:] }
        return Dictionary(uniqueKeysWithValues: piece.cells.map {
            ((target.row + $0.row) * Game.size + target.col + $0.col, piece.color)
        })
    }

    private func trayPiece(_ slot: Int, _ layout: Layout) -> some View {
        ZStack {
            Color.clear
            if let piece = store.game.tray[slot], drag?.slot != slot {
                PieceView(piece: piece, cell: layout.trayCell)
                    .opacity(store.game.fitsAnywhere(piece) ? 1 : 0.35)
            }
        }
        .frame(width: layout.slotWidth, height: layout.slotWidth)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("slot\(slot)")
        .accessibilityLabel("Piece \(slot + 1)")
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .named("game"))
                .updating($drag) { value, state, _ in
                    state = Drag(slot: slot, location: value.location)
                }
                .onEnded { value in
                    guard let piece = store.game.tray[slot] else { return }
                    let target = layout.target(piece, at: value.location)
                    store.place(slot: slot, row: target.row, col: target.col)
                }
        )
        .position(layout.slotCenter(slot))
    }

    private var gameOver: some View {
        ZStack {
            Color.black.opacity(0.7).ignoresSafeArea()
            VStack(spacing: 14) {
                Text("No more moves").font(.system(.title, design: .rounded).bold())
                Text("\(store.game.score)")
                    .font(.system(size: 64, weight: .heavy, design: .rounded))
                Text("Best \(store.best)").foregroundColor(.white.opacity(0.65))
                Button { store.restart() } label: {
                    Text("Play again")
                        .font(.system(.title3, design: .rounded).bold())
                        .padding(.horizontal, 36).padding(.vertical, 14)
                        .background(Capsule().fill(blockColors[5]))
                }
                .padding(.top, 10)
            }
            .foregroundColor(.white)
        }
    }
}

private struct PieceView: View {
    let piece: Piece
    let cell: CGFloat

    var body: some View {
        ZStack {
            ForEach(piece.cells, id: \.self) { c in
                BlockView(color: piece.color, cell: cell)
                    .position(x: (CGFloat(c.col) + 0.5) * cell, y: (CGFloat(c.row) + 0.5) * cell)
            }
        }
        .frame(width: CGFloat(piece.cols) * cell, height: CGFloat(piece.rows) * cell)
    }
}

private struct BlockView: View {
    let color: Int
    let cell: CGFloat

    var body: some View {
        RoundedRectangle(cornerRadius: cell * 0.16)
            .fill(blockColors[color])
            .overlay(
                RoundedRectangle(cornerRadius: cell * 0.1)
                    .fill(Color.white.opacity(0.22))
                    .padding(cell * 0.17))
            .padding(1)
            .frame(width: cell, height: cell)
    }
}
