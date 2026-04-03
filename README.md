# MBBurstPicker

A SwiftUI color/item picker that bursts open from a single tappable circle into a grid of selectable items.

**Requires iOS 17+**

## Features

- Tap a circle → grid bursts open with a radial wave animation
- Items **nearest the current selection animate in first** (delay = 0), farther items follow progressively — driven by Euclidean distance, not a fixed row/column order
- On close, the reverse: farthest items collapse first, nearest last
- Selected item transitions smoothly between the trigger circle and the grid via `matchedGeometryEffect`
- Generic over any `Hashable` item type
- Multiple independent pickers on the same screen

## Installation

Add the package in Xcode: **File → Add Package Dependencies**, then paste the repo URL.

Or add it to `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/mark-x64/MBBurstPicker", from: "1.0.0")
]
```

## Usage

Declare one `MBBurstPickerState` per picker, then place a **trigger** in your layout and an **overlay** at the ZStack top level.

```swift
import MBBurstPicker

struct ContentView: View {
    let colors: [Color] = [
        .brown, .red, .pink, .orange, .yellow, .green,
        .teal, .mint, .cyan, .blue, .purple, .indigo
    ]

    @State var picker1 = MBBurstPickerState(items: colors, selection: Color.blue)
    @State var picker2 = MBBurstPickerState(items: colors, selection: Color.orange)

    var body: some View {
        ZStack {
            // ─── Main content ───────────────────────────────────────────
            VStack(spacing: 12) {
                HStack {
                    picker1.trigger { Circle().foregroundStyle($0) }  // ① trigger
                    Text("Code")
                        .font(.title2).bold()
                    Spacer()
                }
                .padding()
                .background(Capsule().foregroundStyle(.thinMaterial))
                .zIndex(picker1.zLevel)   // keeps row on top during animation

                HStack {
                    picker2.trigger { Circle().foregroundStyle($0) }
                    Text("Design")
                        .font(.title2).bold()
                    Spacer()
                }
                .padding()
                .background(Capsule().foregroundStyle(.thinMaterial))
                .zIndex(picker2.zLevel)
            }
            .padding()

            // ─── Overlay layers (one per picker, at ZStack top) ─────────
            picker1.overlay { Circle().foregroundStyle($0) }          // ② overlay
            picker2.overlay { Circle().foregroundStyle($0) }
        }
    }
}
```

### Why two call sites?

The **trigger** (① circle button) lives wherever you need it in your layout.  
The **overlay** (② expanded grid) must be placed at the top of a `ZStack` so it can cover the full screen — if it were anchored to the trigger's bounds, the grid would follow the circle's position rather than centering on screen.

### MBBurstPickerState parameters

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `items` | `[Item]` | — | All selectable items, laid out row-by-row |
| `columns` | `Int` | `4` | Grid column count |
| `selection` | `Item` | — | Initially selected item |
| `cellSize` | `CGFloat` | `60` | Width & height of each cell |
| `spacing` | `CGFloat` | `20` | Gap between cells |

### `picker.zLevel`

A `Double` that is `10` while the picker is animating and `0` when fully at rest. Apply it via `.zIndex(picker.zLevel)` on the row containing the trigger so the transition isn't obscured by sibling rows.

## Animation design

| Phase | Selected item | Other items |
|-------|--------------|-------------|
| **Open** | `matchedGeometryEffect` from trigger → grid position | `scale` + `offset` burst, closest first (delay = 0) |
| **Close** | `matchedGeometryEffect` from grid → trigger | `scale` + `offset` collapse, farthest first (delay = 0) |

## Requirements

- iOS 17+
- Swift 5.9+
