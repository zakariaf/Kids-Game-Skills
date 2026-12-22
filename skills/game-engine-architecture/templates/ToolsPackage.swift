// swift-tools-version: 6.0
// Template: the Mac-only tools package that bakes the art and the sounds and renders the review frames.
// Never shipped. Copy to Tools/Package.swift; the Makefile runs `cd Tools && swift run ArtBake|SoundBake|Frames`.
//
// Language mode: the game package (templates/Package.swift) builds in Swift 6. These tool targets build in Swift 5
// mode on purpose: the bake code splits pixel rows over threads and shares raw buffer pointers between them by hand
// (code-made-art/examples/Seeded.swift `parallelRows`, LayerBake), which Swift 6 flags as non-Sendable captures.
// Swift 5 mode keeps the zero-warnings gate green without wrapping every buffer. If you would rather build the tools
// in Swift 6, delete `swiftSettings: v5`, mark the body `@Sendable` (`parallelRows(_ n: Int, _ body: @Sendable (Int) -> Void)`)
// and wrap the buffer pointers in an `@unchecked Sendable` struct.
import PackageDescription

let v5: [SwiftSetting] = [.swiftLanguageMode(.v5)]

let package = Package(
    name: "Tools",
    platforms: [.macOS(.v15)],
    dependencies: [.package(path: "../Packages/Game")],
    targets: [
        // Bakes every image to App/Resources. Pure core types only (seeded randomness, shapes, the cast's data);
        // never the scene or render modules. The manifest struct is written here and in the game on purpose.
        .executableTarget(name: "ArtBake", dependencies: [
            .product(name: "GameCore", package: "Game"),
        ], swiftSettings: v5),
        // Synthesises every sound file named by the `Sound` and `Bed` enums. templates/WorldDelegate.swift puts them in
        // the world module; keep the bake off the scene by moving the enums down to GameMotion and depending on that.
        .executableTarget(name: "SoundBake", dependencies: [
            .product(name: "GameMotion", package: "Game"),
        ], swiftSettings: v5),
        // The review tool: renders the real scene offscreen at the canonical sizes (render-judge-fix-loop).
        .executableTarget(name: "Frames", dependencies: [
            .product(name: "GameCore", package: "Game"), .product(name: "GameMotion", package: "Game"),
            .product(name: "GameRender", package: "Game"), .product(name: "GameWorld", package: "Game"),
            .product(name: "GameSamples", package: "Game"),
        ], swiftSettings: v5),
    ]
)
