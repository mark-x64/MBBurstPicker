import SwiftUI

/// 每个 Burst Picker 对应一个 State 实例，在触发器和展开层之间共享全部状态。
///
/// 使用方式（两处调用）：
/// ```swift
/// @State var picker = MBBurstPickerState(items: colors, selection: Color.blue)
///
/// // ① 布局中放触发圆圈，并把 zLevel 应用到整个 row 上：
/// HStack {
///     picker.trigger { Circle().foregroundStyle($0) }
///     Text("Label")
///     Spacer()
/// }
/// .zIndex(picker.zLevel)   // ← 动画期间保持 row 在顶层
///
/// // ② ZStack 顶层放展开 Grid：
/// picker.overlay { Circle().foregroundStyle($0) }
/// ```
@Observable
public final class MBBurstPickerState<Item: Hashable> {

    // MARK: - Public

    public var selection: Item
    public let items: [Item]
    public let columns: Int
    public let cellSize: CGFloat
    public let spacing: CGFloat

    /// 动画期间为 10，完全归位后重置为 0。
    /// 应用到包含触发器的整个 row 上，确保动画期间不被其他 row 遮挡。
    public var zLevel: Double = 0

    // MARK: - Internal animation state

    var isExpanded = false
    var offsets: [[CGPoint]]
    var scales: [[CGFloat]]

    /// 由触发器在 onAppear 时注入，overlay 用同一个 ID 做 matchedGeometryEffect。
    /// Namespace.ID 是值类型，可以安全地跨 View 传递。
    var namespace: Namespace.ID? = nil

    // MARK: - Derived

    var rows: Int { (items.count + columns - 1) / columns }
    var step: CGFloat { cellSize + spacing }

    var selPos: (row: Int, col: Int) {
        guard let idx = items.firstIndex(of: selection) else { return (0, 0) }
        return (idx / columns, idx % columns)
    }

    // MARK: - Init

    public init(
        items: [Item],
        columns: Int = 4,
        selection: Item,
        cellSize: CGFloat = 60,
        spacing: CGFloat = 20
    ) {
        self.items = items
        self.columns = columns
        self.selection = selection
        self.cellSize = cellSize
        self.spacing = spacing
        let r = (items.count + columns - 1) / columns
        offsets = Array(repeating: Array(repeating: CGPoint.zero, count: columns), count: r)
        scales  = Array(repeating: Array(repeating: CGFloat(0), count: columns), count: r)
    }

    // MARK: - View factories

    /// 触发器圆圈，放在布局中任意位置。
    public func trigger<Cell: View>(@ViewBuilder cell: @escaping (Item) -> Cell) -> some View {
        MBBurstTrigger(state: self, cell: cell)
    }

    /// 展开 Grid 层，放在 ZStack 顶层或根视图的 `.overlay { }` 中。
    public func overlay<Cell: View>(@ViewBuilder cell: @escaping (Item) -> Cell) -> some View {
        MBBurstOverlay(state: self, cell: cell)
    }
}
