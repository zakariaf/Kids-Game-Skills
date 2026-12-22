// swift-tools-version: 6.0
// Template: the game's engine as one local Swift package, layered so that everything below the scene
// runs headless on a Mac in `swift test` and in the review tool. Copy to Packages/Game/Package.swift.
//
// Dependency arrows only point down:  GameWorld -> GameRender / GameMotion -> GameCore.
// scripts/check_layers.sh enforces the forbidden imports per module by grep.
//
// Tools version 6 builds every target in the Swift 6 language mode: complete concurrency checking.
import PackageDescription

let package = Package(
    name: "Game",
    // macOS so tests and the review tool run without a simulator.
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "GameCore", targets: ["GameCore"]),
        .library(name: "GameMotion", targets: ["GameMotion"]),
        .library(name: "GameRender", targets: ["GameRender"]),
        .library(name: "GameWorld", targets: ["GameWorld"]),
        .library(name: "GameSamples", targets: ["GameSamples"]),
        .library(name: "Overlays", targets: ["Overlays"]),
    ],
    targets: [
        // Pure logic: rules, geometry, the model, seeded randomness, the save codec. No rendering, no UI,
        // no audio, no clock. Everything here is unit tested.
        .target(name: "GameCore"),
        // Timelines (directors), layout, cues and small rules. Pure as well.
        .target(name: "GameMotion", dependencies: ["GameCore"]),
        // Nodes and shaders that SHOW what the core computes. SpriteKit here; no UIKit, no sound.
        .target(name: "GameRender", dependencies: ["GameCore"]),
        // The whole play world as one scene. Talks outward only through WorldDelegate.
        .target(name: "GameWorld", dependencies: ["GameCore", "GameMotion", "GameRender"]),
        // Imitated input for tests and the review tool. Never linked by the app.
        .target(name: "GameSamples", dependencies: ["GameCore"]),
        // SwiftUI screens outside play (settings, a grown-ups' area). What they guard is up to the app.
        .target(name: "Overlays", dependencies: ["GameMotion", "GameCore"]),

        .testTarget(name: "GameCoreTests", dependencies: ["GameCore", "GameSamples"]),
        .testTarget(name: "GameMotionTests", dependencies: ["GameMotion", "GameCore"]),
        // Uses `@testable import GameWorld`; in release that needs -enable-testing (see the Makefile).
        .testTarget(name: "GameWorldTests", dependencies: ["GameWorld", "GameRender", "GameMotion", "GameCore", "GameSamples"]),
    ]
)
