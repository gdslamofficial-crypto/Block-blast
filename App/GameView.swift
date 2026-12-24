import SwiftUI

let blockColors: [Color] = [
    Color(red: 0.90, green: 0.20, blue: 0.22), Color(red: 0.96, green: 0.49, blue: 0.13),
    Color(red: 0.98, green: 0.76, blue: 0.14), Color(red: 0.25, green: 0.73, blue: 0.27),
    Color(red: 0.22, green: 0.72, blue: 0.93), Color(red: 0.20, green: 0.38, blue: 0.90),
    Color(red: 0.55, green: 0.33, blue: 0.86),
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
        CGRect(x: (size.width - boardSide) / 2, y: top, width: boardSide, height: boardSide)
    }
    /// Spare height on tall phones is shared above and below the game.
    var spare: CGFloat { max(0, size.height - 150 - boardSide - 16 - slotWidth) }
    var top: CGFloat { 150 + spare * 0.3 }
    var slotWidth: CGFloat { boardSide / 3 }

    /// Tray pieces are drawn as large as their slot allows.
    func trayCell(_ piece: Piece) -> CGFloat {
        min(cell * 0.62, slotWidth * 0.94 / CGFloat(max(piece.rows, piece.cols)))
    }

    func slotCenter(_ slot: Int) -> CGPoint {
        CGPoint(x: board.minX + slotWidth * (CGFloat(slot) + 0.5),
                y: board.maxY + 16 + spare * 0.25 + slotWidth / 2)
    }

    /// The dragged piece floats above the finger so it stays visible.
    func dragCenter(_ piece: Piece, at finger: CGPoint) -> CGPoint {
        CGPoint(x: finger.x, y: finger.y - 48 - CGFloat(piece.rows) * cell / 2)
    }

    func boardCenter(_ piece: Piece, _ move: Move) -> CGPoint {
        CGPoint(x: board.minX + (CGFloat(move.col) + CGFloat(piece.cols) / 2) * cell,
                y: board.minY + (CGFloat(move.row) + CGFloat(piece.rows) / 2) * cell)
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
    @State private var menuOpen = false
    @AppStorage("theme") private var theme = 0

    var body: some View {
        GeometryReader { geo in
            let layout = Layout(size: geo.size)
            ZStack(alignment: .topLeading) {
                topBar
                    .frame(width: layout.boardSide, height: 44)
                    .position(x: geo.size.width / 2, y: 28)
                Text("\(store.game.score)")
                    .font(.system(size: 60, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                    .shadow(color: .black.opacity(0.25), radius: 0, y: 3)
                    .accessibilityIdentifier("score")
                    .position(x: geo.size.width / 2, y: (50 + layout.top) / 2)

                board(layout)
                    .frame(width: layout.boardSide, height: layout.boardSide)
                    .position(x: layout.board.midX, y: layout.board.midY)

                ForEach(0..<3, id: \.self) { slot in trayPiece(slot, layout) }

                if let drag = drag, let piece = store.game.tray[drag.slot] {
                    PieceView(piece: piece, cell: layout.cell)
                        .position(layout.dragCenter(piece, at: drag.location))
                        .allowsHitTesting(false)
                }

                if let flight = store.flight, let piece = store.game.tray[flight.move.slot] {
                    PieceView(piece: piece, cell: layout.cell)
                        .scaleEffect(flight.landed ? 1 : layout.trayCell(piece) / layout.cell)
                        .position(flight.landed ? layout.boardCenter(piece, flight.move)
                                                : layout.slotCenter(flight.move.slot))
                        .allowsHitTesting(false)
                }

                if let burst = store.burst {
                    BurstView(burst: burst, cell: layout.cell)
                        .id(burst.id)
                        .frame(width: layout.boardSide, height: layout.boardSide)
                        .position(x: layout.board.midX, y: layout.board.midY)
                        .allowsHitTesting(false)
                }

                if store.game.isOver { gameOver }

                MenuView(store: store, isOpen: $menuOpen, theme: $theme)
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 30).onEnded { value in
                let across = value.translation.width
                guard abs(across) > 60, abs(across) > abs(value.translation.height) else { return }
                withAnimation(.easeOut(duration: 0.25)) { menuOpen = across > 0 }
            })
            .frame(width: geo.size.width, height: geo.size.height)
            .coordinateSpace(name: "game")
        }
        .background(
            Theme.at(theme).gradient.ignoresSafeArea())
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "crown.fill").font(.system(size: 24))
            Text("\(store.best)")
                .font(.system(size: 26, weight: .heavy, design: .rounded))
                .accessibilityLabel("Best \(store.best)")
            Spacer()
            Button { withAnimation(.easeOut(duration: 0.25)) { menuOpen = true } } label: {
                Image(systemName: "gearshape.fill").font(.system(size: 27))
                    .foregroundColor(.white)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Menu")
        }
        .foregroundColor(blockColors[2])
    }

    private func board(_ layout: Layout) -> some View {
        let preview = previewSquares(layout)
        return ZStack {
            RoundedRectangle(cornerRadius: 6).fill(Color(red: 0.09, green: 0.12, blue: 0.27)).padding(-4)
            ForEach(0..<(Game.size * Game.size), id: \.self) { square in
                ZStack {
                    Rectangle().fill(Color(red: 0.14, green: 0.18, blue: 0.36)).padding(0.5)
                    if let color = store.game.board[square] {
                        BlockView(color: color, cell: layout.cell)
                    } else if let color = preview[square] {
                        BlockView(color: color, cell: layout.cell).opacity(0.4)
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
            if let piece = store.game.tray[slot], drag?.slot != slot, store.flight?.move.slot != slot {
                PieceView(piece: piece, cell: layout.trayCell(piece))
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
                    store.place(Move(slot: slot, row: target.row, col: target.col))
                }
        )
        .allowsHitTesting(!store.autoPlay)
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

/// A block with bevelled edges: light on top, dark underneath.
private struct BlockView: View {
    let color: Int
    let cell: CGFloat

    var body: some View {
        let edge = cell * 0.17
        ZStack {
            blockColors[color]
            Bevel(side: 0, edge: edge).fill(Color.white.opacity(0.45))
            Bevel(side: 1, edge: edge).fill(Color.black.opacity(0.14))
            Bevel(side: 2, edge: edge).fill(Color.black.opacity(0.32))
            Bevel(side: 3, edge: edge).fill(Color.white.opacity(0.18))
        }
        .frame(width: cell - 0.5, height: cell - 0.5)
        .clipShape(RoundedRectangle(cornerRadius: cell * 0.04))
        .frame(width: cell, height: cell)
    }
}

/// One edge of a block: 0 top, 1 right, 2 bottom, 3 left.
private struct Bevel: Shape {
    let side: Int
    let edge: CGFloat

    func path(in rect: CGRect) -> Path {
        let inner = rect.insetBy(dx: edge, dy: edge)
        func corners(_ r: CGRect) -> [CGPoint] {
            [CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.minY),
             CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY)]
        }
        let a = corners(rect), b = corners(inner), n = (side + 1) % 4
        var path = Path()
        path.addLines([a[side], a[n], b[n], b[side]])
        path.closeSubpath()
        return path
    }
}

/// Cleared blocks spin away while the points pop up.
private struct BurstView: View {
    let burst: Burst
    let cell: CGFloat
    @State private var gone = false
    @State private var popped = false
    @State private var faded = false

    private var praise: String {
        if burst.combo > 1 { return "Combo \(burst.combo)" }
        switch burst.squares.count {
        case ...8: return "Nice!"
        case ...16: return "Super!"
        default: return "Wow!"
        }
    }

    var body: some View {
        ZStack {
            ForEach(burst.squares.keys.sorted(), id: \.self) { square in
                let row = square / Game.size, col = square % Game.size
                BlockView(color: burst.squares[square] ?? 0, cell: cell)
                    .brightness(gone ? 0.5 : 0)
                    .scaleEffect(gone ? 0.01 : 1)
                    .rotationEffect(.degrees(gone ? 120 : 0))
                    .animation(.easeIn(duration: 0.3).delay(Double(row + col) * 0.02), value: gone)
                    .position(x: (CGFloat(col) + 0.5) * cell, y: (CGFloat(row) + 0.5) * cell)
            }
            VStack(spacing: 0) {
                Text(praise).font(.system(size: 40, weight: .black, design: .rounded))
                    .foregroundColor(blockColors[2])
                Text("+\(burst.points)").font(.system(size: 30, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
            }
            .shadow(color: .black.opacity(0.6), radius: 4, y: 2)
            .scaleEffect(popped ? 1 : 0.3)
            .opacity(faded ? 0 : 1)
            .offset(y: faded ? -40 : 0)
        }
        .onAppear {
            gone = true
            withAnimation(.spring(response: 0.3, dampingFraction: 0.55)) { popped = true }
            withAnimation(.easeIn(duration: 0.3).delay(0.7)) { faded = true }
        }
    }
}
