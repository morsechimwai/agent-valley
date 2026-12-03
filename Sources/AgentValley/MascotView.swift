import AgentValleyCrew
import SwiftUI

/// The dot at a mascot's corner. Red is kept for the one state that is certain to need the
/// person; an agent that has only gone quiet may or may not, and gets white.
enum MascotFlag: Equatable {
    case quiet, needsYou

    init?(status: AgentStatus) {
        switch status {
        case .quiet: self = .quiet
        case .needsYou: self = .needsYou
        case .working, .done: return nil
        }
    }

    var color: Color {
        self == .needsYou ? MascotFlag.red : .white
    }

    /// The colour of "needs you", here and on the bar's count.
    static let red = Color(red: 1.0, green: 0.27, blue: 0.23)
}

/// What an agent at work is busy with, by the tool call it has open. Each has a thing to hold.
/// New cases go at the end: the terminal's font counts through them in this order.
enum Activity: Equatable, CaseIterable {
    /// No call open: the model is working out what to say or do next.
    case thinking
    case reading, typing, running, searching, calling

    /// `tool`: the newest call still waiting for its result, nil with none open. A tool with no
    /// picture of its own leaves the hands empty.
    init?(tool: String?) {
        switch tool {
        case nil: self = .thinking
        case "Read", "WebFetch": self = .reading
        case "Edit", "MultiEdit", "Write", "NotebookEdit": self = .typing
        case "Bash", "BashOutput": self = .running
        case "Grep", "Glob", "WebSearch", "ToolSearch": self = .searching
        case "Agent", "Task": self = .calling
        default: return nil
        }
    }
}

/// A pixel person. While its agent works it blinks and holds a thing that says what the agent is
/// doing, or thinks, chin in hand, between things: it never stands bare and bobs, which read as
/// idle. It looks aside and dims while the agent is quiet, opens its mouth and waves while it
/// calls the person, and fades further with its eyes shut once the agent has finished.
struct MascotView: View {
    let status: AgentStatus
    var kind = MascotKind.general
    var size: CGFloat = 20
    /// The dot at the corner, if any. A row passes its own; the bar passes the one for all agents.
    var flag: MascotFlag?
    /// Whether the flag is drawn as a dot. Not on the bar while the red count stands right beside
    /// the mascot: the count is that flag, and the mascot still calls out.
    var dot = true
    /// Its agent is called busy and has written nothing for a long while: it stops moving.
    var still = false
    /// What its agent is doing, when it works and the tool has a picture.
    var activity: Activity? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The activity on show, and since when. It changes no sooner than `minimumHold` after the
    /// last change: a call can be over in under a second, and a thing in hand must not flicker.
    @State private var shown: Activity? = nil
    @State private var shownSince = Date.distantPast

    static let minimumHold: TimeInterval = 2
    /// Of every round from when the activity began, the thing is in hand for the first part and
    /// put down for the rest: nobody holds a thing the whole time.
    static let round: TimeInterval = 8, inHand: TimeInterval = 6
    /// The one moment drawn under Reduce Motion, where every thing shows what it is.
    static let stillTick = 3

    /// `still` is for a row Claude Code calls busy whose transcript has gone silent: it must not
    /// go on moving as if all were well.
    static func animates(_ status: AgentStatus, reduceMotion: Bool, still: Bool = false) -> Bool {
        status == .working && !reduceMotion && !still
    }

    /// The one carrying the red dot calls the person with a hand up. Under Reduce Motion the hand
    /// stays up and does not move.
    static func waves(_ flag: MascotFlag?, reduceMotion: Bool) -> Bool {
        flag == .needsYou && !reduceMotion
    }

    /// What it holds at `date`, by the round that began `since`: the thing for the first part of
    /// the round, then a thought, as it does with no thing to show. Each agent began its activity
    /// at its own time, so they do not all put things down together. Under Reduce Motion the
    /// thing stays in hand. `atWork`: working, not stalled, not calling the person.
    static func inHand(_ activity: Activity?, atWork: Bool, since: Date, at date: Date, reduceMotion: Bool) -> Activity? {
        guard atWork else { return nil }
        guard let activity, reduceMotion || date.timeIntervalSince(since).truncatingRemainder(dividingBy: round) < inHand else { return .thinking }
        return activity
    }

    /// `cells` with the thing for `activity` in hand at `tick`: a page feeding, a key going
    /// down, a line of output, the glass going over things. All of it inside the twelve by
    /// twelve, so a row is no wider for it.
    static func hold(_ activity: Activity, _ cells: [[Character]], under: Character, tick: Int) -> [[Character]] {
        var cells = cells
        func put(_ x: Int, _ y: Int, _ cell: Character) {
            if cells.indices.contains(y), cells[y].indices.contains(x) { cells[y][x] = cell }
        }
        func draw(_ rows: [String], _ left: Int, _ top: Int) {
            for (y, row) in rows.enumerated() { for (x, cell) in row.enumerated() where cell != "." { put(left + x, top + y, cell) } }
        }
        switch activity {
        case .thinking:
            // Chin in hand, looking one way and then the other, the dots of a thought coming.
            Person.turnEyes(&cells, by: tick / 4 % 2 == 0 ? -1 : 1, under: under)
            draw(["SS", "SS", "c"], 2, 8)
            put(1, 11, "c")
            for dot in 0..<min(tick % 6, 3) { put(dot * 2, 0, "q") }
        case .reading:
            // A printout off the line printer, its green bars rolling up as it is read.
            Person.turnEyes(&cells, by: 1, under: under)
            let roll = tick / 2 % 2
            for y in 4...10 { for x in 9...11 { put(x, y, (y + roll) / 2 % 2 == 1 ? "Q" : "q") } }
            for y in [5, 7, 9] { put(11, y, "z") }
            for (x, y) in [(10, 5), (9, 7), (10, 7), (10, 9)] where y - roll >= 4 { put(x, y - roll, "x") }
            draw(["S", "S", ".qQ"], 8, 9)
        case .typing:
            // A keyboard, one finger down at a time.
            draw([".kdkdkdkdkd", ".dkdkdkdkdk"], 0, 10)
            let fingers = [2, 3, 8, 9], down = tick % 4
            for (index, x) in fingers.enumerated() { put(x, index == down ? 10 : 9, "S") }
            put(fingers[down], 11, "w")
        case .running:
            // A terminal at the elbow, output running down its green screen.
            Person.turnEyes(&cells, by: 1, under: under)
            draw(["vvvvv", "veeev", "veeev", "vvvvv", ".vvv."], 7, 7)
            draw([["g.g", "gg."], ["gg.", "g.g"], ["g.g", "g.."], ["gg.", "g.."]][tick % 4], 8, 8)
        case .searching:
            // A magnifying glass going over things, an eye big behind it.
            let step = tick / 2 % 4, left = [5, 6, 6, 5][step], top = [3, 3, 4, 4][step]
            draw([".GGG.", "GLoLG", "GLoLG", "GLLLG", ".GGG.", "....n", ".....n", "......s"], left, top)
        case .calling:
            // On the phone to a helper, talking.
            if tick % 2 == 0 { for y in cells.indices { for x in cells[y].indices where cells[y][x] == "m" { cells[y][x] = "M" } } }
            draw(["rr", "rr", "r.", "rs", "rs", "rr", "rr", "R.", ".R"], 0, 3)
        }
        return cells
    }

    var body: some View {
        let moving = Self.animates(status, reduceMotion: reduceMotion, still: still)
        let waving = Self.waves(flag, reduceMotion: reduceMotion)
        let person = kind.person
        let fade = Person.fade(status)
        // Only at work, and never while it calls the person: the wave must say the most.
        let atWork = status == .working && !still && flag != .needsYou
        TimelineView(.animation(minimumInterval: 0.4, paused: !moving && !waving)) { context in
            let tick = Int(context.date.timeIntervalSinceReferenceDate / 0.4)
            let posed = person.posed(status: status, callsOut: flag == .needsYou,
                                     blink: moving && tick % 8 == 0, wave: waving ? tick : 0)
            let holding = Self.inHand(shown, atWork: atWork, since: shownSince, at: context.date, reduceMotion: reduceMotion)
            Pixels(cells: holding.map { Self.hold($0, posed, under: person.underEyes, tick: moving ? tick : Self.stillTick) } ?? posed,
                   size: size, colour: person.colour)
            .opacity(fade)
        }
        .task(id: activity) {
            let wait = Self.minimumHold - Date.now.timeIntervalSince(shownSince)
            if wait > 0 { try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000)) }
            guard !Task.isCancelled else { return }
            shown = activity
            shownSince = .now
        }
        .overlay(alignment: .topTrailing) {
            if let flag, dot {
                // A black ring keeps the dot apart from the mascot's own colours.
                Circle().fill(flag.color)
                    .frame(width: size * 0.4, height: size * 0.4)
                    .overlay(Circle().strokeBorder(Color.black, lineWidth: size * 0.07))
                    .offset(x: size * 0.25, y: -size * 0.12)
            }
        }
        // The row says the type and the model in words; the person repeats the type.
        .accessibilityHidden(true)
    }
}

/// What the bar shows with nothing left to do: a mug of coffee, its steam swaying. Under Reduce
/// Motion the steam holds still.
struct Mug: View {
    var size: CGFloat = 18

    /// The steam leans one way, then the other. Below it nothing moves.
    static let frames: [[String]] = [[
        "...l..l.....",
        "....l..l....",
        "...l..l.....",
        "....l..l....",
    ], [
        "....l..l....",
        "...l..l.....",
        "....l..l....",
        "...l..l.....",
    ]].map { $0 + [
        "............",
        ".PnnnnnnP...",
        ".ppppppppPP.",
        ".pppppppp.P.",
        ".pppppppp.P.",
        ".ppppppppPP.",
        ".pppppppp...",
        "..PPPPPP....",
    ] }

    static func hex(_ cell: Character) -> UInt32? {
        switch cell {
        case "p": 0xF2EAD8  // the mug, a diner's cream
        case "P": 0xE07B39  // its orange rim, handle and foot
        case "n": 0x4A2C1A  // the coffee
        case "l": 0xFFFFFF  // steam
        default: nil
        }
    }

    static func colour(_ cell: Character) -> Color? {
        hex(cell).map(rgb)
    }

    var body: some View {
        Flipbook(frames: Self.frames, colour: Self.colour, size: size)
    }
}

/// What the bar shows in the mug's place once a plan limit has run out: the crew has gone
/// fishing, and a fish on the line flicks its tail. Under Reduce Motion it holds still.
struct Fish: View {
    var size: CGFloat = 18

    /// The tail up, then down. The line and the body stay put.
    static let frames: [[String]] = [[
        ".l...FF...F.",
        ".l.FFFFF.FF.",
        ".lFffffffFF.",
        ".ffeffffffF.",
        "..wwwwwwwF..",
        "...wwwww....",
        "............",
    ], [
        ".l...FF.....",
        ".l.FFFFF....",
        ".lFffffffF..",
        ".ffeffffffF.",
        "..wwwwwwwFF.",
        "...wwwww.FF.",
        "..........F.",
    ]].map { Array(repeating: ".l..........", count: 5) + $0 }

    static func hex(_ cell: Character) -> UInt32? {
        switch cell {
        case "l": 0xFFFFFF  // the line
        case "F": 0x4F7A8C  // its back, fins and tail
        case "f": 0x8DB6C4  // its silver side
        case "w": 0xE6EEF0  // its belly
        case "e": 0x1C1C1C  // its eye
        default: nil
        }
    }

    static func colour(_ cell: Character) -> Color? {
        hex(cell).map(rgb)
    }

    var body: some View {
        Flipbook(frames: Self.frames, colour: Self.colour, size: size)
    }
}

/// In the fish's place once the weekly limit has run out: the crew took the van, surfboard on
/// the roof, and the road goes by under it. Under Reduce Motion it holds still.
struct Van: View {
    var size: CGFloat = 18

    static let frames: [[String]] = ["g...g...g...", "..g...g...g."].map { road in [
        "............",
        "............",
        "...tttttttt.",
        "..pppppppp..",
        ".pwwpwwpwwp.",
        ".pwwpwwpwwp.",
        ".pppppppppp.",
        ".oooooooooo.",
        ".oooooooooo.",
        ".oKKooooKKo.",
        "..KK....KK..",
        road,
    ] }

    static func hex(_ cell: Character) -> UInt32? {
        switch cell {
        case "p": 0xF2EAD8  // the upper half, the mug's cream
        case "o": 0xE07B39  // the lower half, the mug's orange
        case "w": 0x3A4A58  // windows
        case "t": 0x3E9C9A  // the surfboard
        case "K": 0x222222  // tyres
        case "g": 0x808080  // the road's lines
        default: nil
        }
    }

    static func colour(_ cell: Character) -> Color? {
        hex(cell).map(rgb)
    }

    var body: some View {
        Flipbook(frames: Self.frames, colour: Self.colour, size: size)
    }
}

/// Two frames in turn, a little under a second each. Under Reduce Motion the first, held still.
struct Flipbook: View {
    let frames: [[String]]
    let colour: (Character) -> Color?
    let size: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.8, paused: reduceMotion)) { context in
            let frame = reduceMotion ? 0 : Int(context.date.timeIntervalSinceReferenceDate / 0.8) % frames.count
            Pixels(cells: frames[frame].map(Array.init), size: size, colour: colour)
        }
        .accessibilityHidden(true)
    }
}

/// A finished sub-agent's work in the book, before its name: a page with its corner turned down,
/// as a Markdown file is drawn.
struct DocIcon: View {
    /// Cells as big as a 14-point mascot's.
    var size: CGFloat = 8 * 14 / 12

    static let cells: [String] = [
        "pppppF..",
        "pppppFF.",
        "pppppFFF",
        "pppppppp",
        "pttttttp",
        "pppppppp",
        "pttttttp",
        "pppppppp",
        "ptttttpp",
        "pppppppp",
    ]

    var body: some View {
        Pixels(cells: Self.cells.map(Array.init), size: size, colour: { ($0 == "F" ? 0xC9BFA5 : DoneBook.hex($0)).map(rgb) })
            .accessibilityHidden(true)
    }
}

/// Before "N done": the finished work filed in a green ledger, shut until the person opens it to
/// the documents inside. Green is the colour of done: red is for what waits on the person.
struct DoneBook: View {
    /// Whether it is open to its documents.
    var open = false
    /// Cells as big as a 20-point mascot's.
    var size: CGFloat = 20 * 10 / 12

    static let shut: [String] = [
        "SCCCCCCCC.",
        "SCCCCCCCCp",
        "SCLLLLLCCp",
        "SCCCCCCCCp",
        "SCCCCCCCCp",
        "SCCCCCCCCp",
        ".ppppppLpp",
        ".......L..",
    ]

    static let opened: [String] = [
        ".ppp..ppp.",
        "ppppggpppp",
        "pttpggpttp",
        "ppppggpppp",
        "pttpggpttp",
        "ppppggpppp",
        "CCCCLLCCCC",
        "....LL....",
    ]

    static func hex(_ cell: Character) -> UInt32? {
        switch cell {
        case "C": 0x2F7D4A  // the green cloth cover
        case "S": 0x1F5A34  // its spine
        case "L": 0xD9B44A  // the gold label and ribbon
        case "p": 0xEFE6CF  // paper
        case "g": 0xD8CDAF  // the fold between the pages
        case "t": 0x9A8F78  // writing
        default: nil
        }
    }

    var body: some View {
        // "1 done" says it in words, and the line's value says whether its lines show.
        Pixels(cells: (open ? Self.opened : Self.shut).map(Array.init), size: size, colour: { Self.hex($0).map(rgb) })
            .accessibilityHidden(true)
    }
}

