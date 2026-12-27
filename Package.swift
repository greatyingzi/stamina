// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Stamina",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "Stamina", targets: ["Stamina"]),
        .executable(name: "StaminaHelper", targets: ["StaminaHelper"]),
    ],
    targets: [
        .executableTarget(
            name: "Stamina",
            path: "Sources/Stamina"
        ),
        .executableTarget(
            name: "StaminaHelper",
            path: "Sources/StaminaHelper"
        ),
    ]
)
