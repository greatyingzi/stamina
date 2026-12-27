// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Decaf",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "Decaf", targets: ["Decaf"]),
        .executable(name: "DecafHelper", targets: ["DecafHelper"]),
    ],
    targets: [
        .executableTarget(
            name: "Decaf",
            path: "Sources/Decaf"
        ),
        .executableTarget(
            name: "DecafHelper",
            path: "Sources/DecafHelper"
        ),
    ]
)
