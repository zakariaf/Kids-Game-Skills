// The device-size matrix: every child-facing target is at least the physical floor, inside the safe area,
// and overlaps no other, on every supported screen in both orientations and on every window size a tablet allows.
// Pure: no simulator, no scene. Runs in milliseconds, so it runs on every change.
//
// Uses `Layout`, `Insets`, `DeviceScale` from Layout.swift. Point sizes and insets below are the public
// iOS figures used in the worked example; refresh the table when new screens ship.

import CoreGraphics
import Testing

struct Screen: CustomStringConvertible, Sendable {
    var name: String, size: CGSize, safe: Insets
    var description: String { "\(name) \(Int(size.width))x\(Int(size.height))" }
}

enum Screens {
    /// Portrait point size and top inset. In landscape a phone's top inset moves to both sides.
    static let phones: [(String, Double, Double, Double)] = [
        ("small phone, home button", 375, 667, 0), ("compact phone", 375, 812, 50), ("phone 6.1", 390, 844, 47),
        ("phone 6.1 island", 393, 852, 59), ("phone 6.3", 402, 874, 62), ("older large phone", 414, 896, 48),
        ("phone 6.7", 430, 932, 59), ("phone 6.9", 440, 956, 62), ("thin phone", 420, 912, 68),
    ]
    static let tablets: [(String, Double, Double)] = [
        ("small tablet", 744, 1133), ("10.2 tablet", 810, 1080), ("10.9 tablet", 820, 1180), ("11 tablet", 834, 1210), ("13 tablet", 1032, 1376),
    ]
    static let all: [Screen] = phones.flatMap { n, w, h, top in
        [Screen(name: n, size: CGSize(width: w, height: h), safe: Insets(top: top, bottom: top > 0 ? 34 : 0)),
         Screen(name: n + " turned", size: CGSize(width: h, height: w), safe: Insets(left: top, bottom: top > 0 ? 21 : 0, right: top))]
    } + tablets.flatMap { n, w, h in
        [Screen(name: n, size: CGSize(width: w, height: h), safe: Insets(top: 24, bottom: 20)),
         Screen(name: n + " turned", size: CGSize(width: h, height: w), safe: Insets(top: 24, bottom: 20))]
    }
}

@Suite struct LayoutTests {
    /// The rule these frames break, or nil. Messages name the frame and the screen, so a failure reads as a bug report.
    static func fault(_ rects: [(String, CGRect)], least: Double, in s: Screen, edgeTouch: Set<String> = []) -> String? {
        let safe = CGRect(x: s.safe.left, y: s.safe.bottom, width: s.size.width - s.safe.left - s.safe.right, height: s.size.height - s.safe.top - s.safe.bottom)
        for (i, (n, r)) in rects.enumerated() {
            if r.width < least - 0.001 || r.height < least - 0.001 { return "\(n) is \(r.size), under \(least) pt" }
            // Bottom tools on a phone on its side may be touched down to the screen edge.
            let room = edgeTouch.contains(n) ? CGRect(x: safe.minX, y: 0, width: safe.width, height: safe.maxY) : safe
            if !room.insetBy(dx: -0.001, dy: -0.001).contains(r) { return "\(n) \(r) leaves the safe area \(safe)" }
            for (m, q) in rects[(i + 1)...] {
                let o = r.intersection(q)
                if !o.isNull, o.width > 0.001, o.height > 0.001 { return "\(n) and \(m) overlap" }
            }
        }
        return nil
    }

    static func fault(_ s: Screen) -> String? {
        let l = Layout(size: s.size, safe: s.safe, pointsPerCm: 64)
        let tools = Set(l.childTargets.map(\.0).filter { $0.hasPrefix("tool") && l.isLow })
        if let f = fault(l.childTargets, least: Layout.minTarget, in: s, edgeTouch: tools) { return "play: " + f }
        // The grown-ups' corner is deliberately small, but still a real target and still clear of everything.
        if let f = fault(l.childTargets + [("grown-up corner", l.grownUpCorner)], least: 44, in: s, edgeTouch: tools) { return "corner: " + f }
        if !zip(l.toolsDrawn, l.toolHits).allSatisfy({ $1.contains($0) }) { return "a drawn tool is larger than its touch frame" }
        return nil
    }

    @Test func theMatrixIsComplete() { #expect(Screens.all.count == 28) }

    @Test(arguments: Screens.all) func everyTargetIsBigFreeAndSafe(_ s: Screen) {
        #expect(Self.fault(s) == nil, "\(s): \(Self.fault(s) ?? "")")
        // The same screen with the status bar hidden and no top inset.
        let bare = Screen(name: s.name + " bare", size: s.size, safe: Insets(left: s.safe.left, bottom: s.safe.bottom, right: s.safe.right))
        #expect(Self.fault(bare) == nil, "\(bare): \(Self.fault(bare) ?? "")")
    }

    /// Resizable tablet windows: every size from the smallest window to full screen, in 7 pt steps.
    @Test func everyWindowSizeATabletAllowsWorks() {
        var faults: [String] = []
        for w in stride(from: 375.0, through: 1376, by: 7) { for h in stride(from: 640.0, through: 1376, by: 7) {
            let s = Screen(name: "window", size: CGSize(width: w, height: h), safe: Insets(top: 24, bottom: 20))
            if let f = Self.fault(s) { faults.append("\(s): \(f)") }
        } }
        #expect(faults.isEmpty, "\(faults.count) window sizes fail, first: \(faults.prefix(5))")
    }

    @Test(arguments: Screens.all) func toolsAreCentred(_ s: Screen) {
        let t = Layout(size: s.size, safe: s.safe, pointsPerCm: 64).toolHits
        #expect(abs(t[0].midX + t[t.count - 1].midX - s.size.width) < 0.001)
    }

    @Test(arguments: Screens.all) func sizeClassesComeFromSizeOnly(_ s: Screen) {
        let l = Layout(size: s.size, safe: s.safe, pointsPerCm: 64)
        #expect(l.isLow == (s.size.width > s.size.height && min(s.size.width, s.size.height) < 700))
    }

    @Test func deviceScale() {
        #expect(DeviceScale.pointsPerCm(isPad: true, nativeShortSide: 1488) == 64)
        #expect(DeviceScale.pointsPerCm(isPad: true, nativeShortSide: 1620) == 52)
        #expect(DeviceScale.pointsPerCm(isPad: false, nativeShortSide: 1206) == 64)
        // The point floor is at least the physical floor on the densest pt/cm in the table.
        #expect(Layout.minTarget >= Layout.minTargetCm * 64)
    }
}
