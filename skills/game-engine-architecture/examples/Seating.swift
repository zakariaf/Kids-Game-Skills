// A pure, deterministic placement solver: where every critter stands so that nobody hides anybody,
// and how large they can be for that. No rendering framework; the scene walks critters to the seats.
//
// Uses `Vec2`, `Box`, `PlayArea` from Layout.swift and `SeededRandom` from Samples.swift.
// Pattern from the worked example; the tolerances below are its tuning, not rules.

import simd

public struct Seating: Sendable {
    /// One guest, in points at full size, relative to its own origin.
    public struct Guest: Sendable {
        /// What is painted, the reach with limbs at rest, and the face (must never be covered).
        public var body: Box, full: Box, face: Box
        /// Where it would like to be: its current seat, or where it was made.
        public var wish: Vec2
        /// Pinned to its wish this time (mid-act, being held).
        public var stays = false
        /// Just arrived: it chooses first and is nobody's neighbour until it has.
        public var isNew = false
        public init(body: Box, full: Box, face: Box, wish: Vec2, stays: Bool = false, isNew: Bool = false) {
            self.body = body; self.full = full; self.face = face; self.wish = wish; self.stays = stays; self.isNew = isNew
        }
    }
    public struct Plan: Sendable { public var seats: [Vec2], scale: Float, fits: Bool }

    public var area: PlayArea
    public init(area: PlayArea) { self.area = area }

    /// Guests get smaller one step at a time, and only when they do not fit. Shrinking beats overlapping.
    public static let steps: [Float] = [1, 0.92, 0.84, 0.76, 0.68, 0.6]
    /// How much of the smaller body may lie under another: bounding boxes are bigger than what is painted.
    static let sliver: Float = 0.06
    /// How much of a face may lie in a neighbour's reach box.
    static let brush: Float = 0.12

    private func box(_ b: Box, _ p: Vec2, _ k: Float) -> Box { Box(min: p + b.min * k, max: p + b.max * k) }

    func isFree(_ g: Guest, at p: Vec2, scale k: Float) -> Bool {
        let b = box(g.full, p, k), s = area.safe
        guard b.min.x >= s.min.x - 0.5, b.max.x <= s.max.x + 0.5, b.min.y >= s.min.y - 0.5, b.max.y <= s.max.y + 0.5 else { return false }
        return !area.keepOut.contains { $0.intersects(b) }
    }

    /// Candidates: a grid across the usable width, rows that just clear each keep-out box, and the wish itself.
    func spots(_ g: Guest, scale k: Float) -> [Vec2] {
        let f = Box(min: g.full.min * k, max: g.full.max * k), s = area.safe, columns = 22, rows = 6
        let left = s.min.x - f.min.x, right = s.max.x - f.max.x, low = s.min.y - f.min.y, high = max(low, s.max.y - f.max.y)
        let clear = area.keepOut.flatMap { [$0.max.y - f.min.y + 1, $0.min.y - f.max.y - 1] }.filter { $0 >= low && $0 <= high }
        var out = isFree(g, at: g.wish, scale: k) ? [g.wish] : []
        for i in 0...columns {
            let x = left < right ? left + (right - left) * Float(i) / Float(columns) : (left + right) / 2
            let ys = (0...rows).map { low + (high - low) * Float($0) / Float(rows) } + clear
            for y in ys where isFree(g, at: Vec2(x, y), scale: k) { out.append(Vec2(x, y)) }
        }
        // A window too small for anybody: at least on the screen.
        return out.isEmpty ? [area.home(near: g.wish, reach: f)] : out
    }

    // MARK: cost

    private struct Seat { var at: Vec2, body: Box, full: Box, face: Box }
    private func seat(_ g: Guest, _ p: Vec2, _ k: Float) -> Seat { Seat(at: p, body: box(g.body, p, k), full: box(g.full, p, k), face: box(g.face, p, k)) }

    /// The share of `a` that lies in `b`.
    private static func share(_ a: Box, _ b: Box) -> Float {
        let o = simd_min(a.max, b.max) - simd_max(a.min, b.min), s = a.size
        return o.x <= 0 || o.y <= 0 ? 0 : o.x * o.y / max(1, s.x * s.y)
    }
    /// 1 is the most that is still all right.
    private static func trouble(_ a: Seat, _ b: Seat) -> Float {
        max(max(share(a.body, b.body), share(b.body, a.body)) / sliver, max(share(a.face, b.full), share(b.face, a.full)) / brush)
    }
    private static func cost(_ a: Seat, _ b: Seat, comfort: Float) -> Float {
        let t = trouble(a, b)
        if t > 1 { return 8 + 6 * t }
        let g = simd_max(a.full.min - b.full.max, b.full.min - a.full.max), gap = max(g.x, g.y)
        // Free air is worth something, up to a point.
        var c = 0.8 * t + max(share(a.full, b.full), share(b.full, a.full)) * 3 + 0.6 * (1 - simd_clamp(gap / comfort, 0, 1))
        // Standing right above another reads as standing on its head: costs more than side by side.
        let over = min(a.full.max.x, b.full.max.x) - max(a.full.min.x, b.full.min.x)
        if over > 0 {
            let s = over / max(1, min(a.full.size.x, b.full.size.x))
            c += 1.2 * s * (1 - simd_clamp(g.y / comfort, 0, 1)) + 2.0 * s * (1 - simd_clamp(g.y / (comfort * 0.3), 0, 1))
        }
        return c
    }

    private func best(_ i: Int, _ guests: [Guest], _ others: [Seat?], _ spots: [Vec2], _ k: Float) -> Vec2 {
        let g = guests[i], m = area.screen.shortest, comfort = m * 0.22
        var at = spots[0], least = Float.infinity
        for p in spots {
            let s = seat(g, p, k), far = simd_distance(p, g.wish)
            // Staying put is preferred: moving at all costs a little, moving far costs more.
            var c = (g.isNew ? 0.7 : 0.5) * far / m + (far > 1 && !g.isNew ? 0.35 : 0)
            for (j, o) in others.enumerated() where j != i {
                if let o { c += Self.cost(s, o, comfort: comfort) }
                if c >= least { break }   // cheap pruning keeps this fast enough for every frame it is needed
            }
            if c < least { least = c; at = p }
        }
        return at
    }

    // MARK: everybody together

    /// Seats near the wishes, at the largest scale step at which nobody covers anybody.
    /// Never fails: if nothing fits even at the smallest step, returns the least bad plan with `fits == false`.
    public func arrange(_ guests: [Guest]) -> Plan {
        guard !guests.isEmpty else { return Plan(seats: [], scale: 1, fits: true) }
        var last = Plan(seats: guests.map(\.wish), scale: 1, fits: false), leastBad = Float.infinity
        for k in Self.steps {
            let spots = guests.map { $0.stays ? [$0.wish] : self.spots($0, scale: k) }
            // Two starting layouts: where they wish to be, and side by side in a line.
            for start in [guests.map(\.wish), inLine(guests, k)] {
                let seats = settle(guests, spots, start, k), worst = trouble(guests, seats, k)
                if worst <= 1 { return Plan(seats: seats, scale: k, fits: true) }
                if worst < leastBad { leastBad = worst; last = Plan(seats: seats, scale: k, fits: false) }
            }
        }
        return last
    }

    /// The most two of them are in each other's way: 1 is still all right. Tests assert on this.
    public func trouble(_ guests: [Guest], _ seats: [Vec2], _ k: Float) -> Float {
        let all = zip(guests, seats).map { seat($0, $1, k) }
        var worst: Float = 0
        for i in all.indices { for j in all.indices where j > i { worst = max(worst, Self.trouble(all[i], all[j])) } }
        return worst
    }

    /// Best response: each in turn takes the best spot given the others, until nobody moves (at most 6 rounds).
    private func settle(_ guests: [Guest], _ spots: [[Vec2]], _ start: [Vec2], _ k: Float) -> [Vec2] {
        var seats = start, taken = zip(guests, start).map { Optional(seat($0, $1, k)) }
        for i in guests.indices where guests[i].isNew { taken[i] = nil }
        // Newcomers choose first; then a fixed order, so the result is deterministic.
        let order = guests.indices.sorted { (guests[$0].isNew ? 0 : 1, $0) < (guests[$1].isNew ? 0 : 1, $1) }
        for _ in 0..<6 {
            var moved = false
            for i in order {
                let p = best(i, guests, taken, spots[i], k)
                if p != seats[i] || taken[i] == nil { moved = true }
                seats[i] = p; taken[i] = seat(guests[i], p, k)
            }
            if !moved { break }
        }
        return seats
    }

    private func inLine(_ guests: [Guest], _ k: Float) -> [Vec2] {
        let line = guests.indices.sorted { guests[$0].wish.x < guests[$1].wish.x }, wide = line.map { guests[$0].full.size.x * k }
        let s = area.safe, slack = (s.size.x - wide.reduce(0, +)) / Float(line.count + 1)
        var seats = guests.map(\.wish), x = s.min.x + slack
        for (i, w) in zip(line, wide) {
            if !guests[i].stays { seats[i].x = x - guests[i].full.min.x * k }
            x += w + slack
        }
        return seats
    }

    /// A new spot for a guest that has stood long enough: free now, with a free path there. Nil if none.
    /// Randomness comes in `inout`, so a test with a fixed seed gets the same stroll every time.
    public func stroll(_ i: Int, _ guests: [Guest], now: [Vec2], scale k: Float, using rng: inout SeededRandom) -> Vec2? {
        let g = guests[i], from = now[i], m = area.screen.shortest, others = guests.indices.filter { $0 != i }
        let places = others.map { seat(guests[$0], now[$0], k) }
        let ways = spots(g, scale: k).filter { let d = simd_distance($0, from); return d > m * 0.12 && d < m * 0.75 }
        guard !ways.isEmpty else { return nil }
        var choice: Vec2?, least = Float.infinity
        for _ in 0..<min(12, ways.count) {
            let to = ways[Int(rng.next() % UInt64(ways.count))], s = seat(g, to, k)
            guard !places.contains(where: { $0.full.intersects(s.full) }),
                  (1...6).allSatisfy({ t in let on = seat(g, from + (to - from) * Float(t) / 6, k); return !places.contains { $0.body.intersects(on.body) } })
            else { continue }
            let c = places.reduce(0) { $0 + Self.cost(s, $1, comfort: m * 0.35) }
            if c < least { least = c; choice = to }
        }
        return choice
    }
}
