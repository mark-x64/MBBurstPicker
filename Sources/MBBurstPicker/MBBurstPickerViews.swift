import SwiftUI

// MARK: - Trigger

/// 触发圆圈。
///
/// - 持有 @Namespace 并在 onAppear 时将 Namespace.ID 注入 state。
/// - 折叠时是 matchedGeometryEffect source；展开时是 destination（跟随 grid 选中格子）。
struct MBBurstTrigger<Item: Hashable, Cell: View>: View {
    let state: MBBurstPickerState<Item>
    let cell: (Item) -> Cell

    @Namespace private var ns

    var body: some View {
        cell(state.selection)
            .frame(width: state.cellSize, height: state.cellSize)
            .matchedGeometryEffect(
                id: "MBBurst",
                in: ns,
                properties: .position,
                anchor: .center,
                isSource: !state.isExpanded
            )
            .opacity(state.isExpanded ? 0 : 1)
            .animation(.bouncy, value: state.isExpanded)
            .onAppear { state.namespace = ns }
            .onTapGesture {
                withAnimation(.bouncy) { state.isExpanded = true }
            }
    }
}

// MARK: - Overlay

/// 展开 Grid 层。放在 ZStack 顶层让 Grid 居中于屏幕。
///
/// - 用本地 @State visible 管理显隐，配合显式 withAnimation 让背景模糊正确淡入淡出
///   （跨 view tree 的 @Observable 变化不携带 animation context，需自行驱动）
/// - 选中项：matchedGeometryEffect 与触发器之间做位置 transition
/// - 其余项：offset + scale burst 动画
struct MBBurstOverlay<Item: Hashable, Cell: View>: View {
    let state: MBBurstPickerState<Item>
    let cell: (Item) -> Cell

    // 本地控制显隐，让背景模糊的淡入淡出有正确的 animation context
    @State private var visible = false

    var body: some View {
        ZStack {
            if visible {
                backdrop
                    .transition(.opacity)
                grid
            }
        }
        // 当 state.isExpanded 变化时，用 .bouncy 驱动本地 visible 切换
        .onChange(of: state.isExpanded) { _, newValue in
            withAnimation(.bouncy) { visible = newValue }
        }
    }

    // MARK: - Backdrop

    private var backdrop: some View {
        Rectangle()
            .foregroundStyle(.thinMaterial)
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture { dismissGrid() }
    }

    // MARK: - Grid

    private var grid: some View {
        let (selRow, selCol) = state.selPos
        return Grid(horizontalSpacing: state.spacing, verticalSpacing: state.spacing) {
            ForEach(0..<state.rows, id: \.self) { row in
                GridRow {
                    ForEach(0..<state.columns, id: \.self) { col in
                        let index = row * state.columns + col
                        if index < state.items.count {
                            gridCell(
                                item: state.items[index],
                                row: row, col: col,
                                selRow: selRow, selCol: selCol
                            )
                        } else {
                            Color.clear.frame(width: state.cellSize, height: state.cellSize)
                        }
                    }
                }
            }
        }
        .padding(8)
        .onAppear {
            // 与原版一致：grid 出现时把 row 提到顶层
            state.zLevel = 10
            animateIn()
        }
    }

    @ViewBuilder
    private func gridCell(item: Item, row: Int, col: Int, selRow: Int, selCol: Int) -> some View {
        let isSelected = row == selRow && col == selCol

        if isSelected, let ns = state.namespace {
            // 选中项：matchedGeometryEffect 与触发器之间做位置 transition
            cell(item)
                .frame(width: state.cellSize, height: state.cellSize)
                .matchedGeometryEffect(
                    id: "MBBurst",
                    in: ns,
                    properties: .position,
                    anchor: .center,
                    isSource: state.isExpanded
                )
                .onTapGesture {
                    state.selection = item
                    dismissGrid()
                }
        } else {
            // 非选中项：burst 动画
            cell(item)
                .frame(width: state.cellSize, height: state.cellSize)
                .scaleEffect(state.scales[row][col])
                .offset(x: state.offsets[row][col].x, y: state.offsets[row][col].y)
                .onTapGesture {
                    state.selection = item
                    dismissGrid()
                }
        }
    }

    // MARK: - Enter animation

    private func animateIn() {
        let (selRow, selCol) = state.selPos

        for i in 0..<state.rows {
            for j in 0..<state.columns {
                state.offsets[i][j] = CGPoint(
                    x: CGFloat(selCol - j) * state.step,
                    y: CGFloat(selRow - i) * state.step
                )
                state.scales[i][j] = 0
            }
        }

        for i in 0..<state.rows {
            for j in 0..<state.columns {
                let d = gridDist(i, j, selRow, selCol)
                withAnimation(.bouncy(duration: 0.5).delay(d * 0.07)) {
                    state.offsets[i][j] = .zero
                    state.scales[i][j]  = 1
                }
            }
        }
    }

    // MARK: - Exit animation

    private func dismissGrid() {
        Task { @MainActor in
            let (selRow, selCol) = state.selPos
            let maxD = maxGridDist(selRow, selCol)

            for i in 0..<state.rows {
                for j in 0..<state.columns {
                    let d = gridDist(i, j, selRow, selCol)
                    let delay = (maxD - d) * 0.045
                    withAnimation(.easeIn(duration: 0.22).delay(delay)) {
                        state.offsets[i][j] = CGPoint(
                            x: CGFloat(selCol - j) * state.step,
                            y: CGFloat(selRow - i) * state.step
                        )
                        state.scales[i][j] = 0
                    }
                }
            }

            // 等非选中项收拢后关闭 overlay，matchedGeometryEffect 驱动选中项飞回触发器
            try? await Task.sleep(for: .seconds(0.15))
            withAnimation(.bouncy) { state.isExpanded = false }

            // 与原版一致：动画完全归位后（2 秒）才重置 zLevel
            try? await Task.sleep(for: .seconds(2))
            withAnimation { state.zLevel = 0 }
        }
    }

    // MARK: - Distance helpers

    private func gridDist(_ r1: Int, _ c1: Int, _ r2: Int, _ c2: Int) -> Double {
        let dr = Double(r1 - r2), dc = Double(c1 - c2)
        return sqrt(dr * dr + dc * dc)
    }

    private func maxGridDist(_ selRow: Int, _ selCol: Int) -> Double {
        var m = 1.0
        for i in 0..<state.rows {
            for j in 0..<state.columns {
                m = max(m, gridDist(i, j, selRow, selCol))
            }
        }
        return m
    }
}

// MARK: - Preview

@ViewBuilder
fileprivate func row(label: String, picker: MBBurstPickerState<Color>) -> some View {
    HStack {
        picker.trigger { Circle().foregroundStyle($0) }
        Text(label)
            .font(.title2).bold()
        Spacer()
    }
    .padding()
    .background(Capsule().foregroundStyle(.thinMaterial))
    .zIndex(picker.zLevel)   // 动画期间保持在顶层
}

fileprivate let colors: [Color] = [
    .brown, .red, .pink, .orange, .yellow, .green,
    .teal, .mint, .cyan, .blue, .purple, .indigo
]

#Preview {
    @Previewable @State var picker1 = MBBurstPickerState(items: colors, selection: Color.blue)
    @Previewable @State var picker2 = MBBurstPickerState(items: colors, selection: Color.orange)
    @Previewable @State var picker3 = MBBurstPickerState(items: colors, selection: Color.indigo)

    ZStack {
        VStack(spacing: 12) {
            row(label: "Code",    picker: picker1)
            row(label: "Design",  picker: picker2)
            row(label: "Reading", picker: picker3)
        }
        .padding()

        picker1.overlay { Circle().foregroundStyle($0) }
        picker2.overlay { Circle().foregroundStyle($0) }
        picker3.overlay { Circle().foregroundStyle($0) }
    }
}
