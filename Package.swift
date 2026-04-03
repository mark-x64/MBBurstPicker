// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "MBBurstPicker",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "MBBurstPicker", targets: ["MBBurstPicker"]),
    ],
    targets: [
        .target(name: "MBBurstPicker"),
    ]
)
