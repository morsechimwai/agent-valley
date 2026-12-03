import SwiftUI

public enum AgentStatus: Equatable {
    /// `needsYou`: a question, a plan or a permission prompt is on screen waiting for the person.
    case working, quiet, needsYou, done
}

/// Who an agent is drawn as. Each kind of agent Claude Code ships is a person of its own; any
/// other type is the general-purpose person, in a shirt picked by the type's name.
public enum MascotKind: Equatable {
    /// Each session's own agent has a look of its own: whoever `Roster` seated in it.
    case lead(LeadLook)
    case general, explore, plan
    /// An index into `Person.otherShirts`.
    case other(shirt: Int)

    /// The agent types Claude Code ships get a fixed person. Any other type takes a shirt from the
    /// pool by its name, so the same type always looks the same. `look`: the session's own agent's.
    public init(type: String, look: LeadLook = LeadLook()) {
        switch type.lowercased() {
        case "main": self = .lead(look)
        case "", "general-purpose": self = .general
        case "explore": self = .explore
        case "plan": self = .plan
        default: self = .other(shirt: Int(Self.hash(type) % UInt32(Person.otherShirts.count)))
        }
    }

    /// FNV-1a, not `hashValue`: that one changes on every launch and would recolour the shirts.
    public static func hash(_ text: String) -> UInt32 {
        text.utf8.reduce(UInt32(2_166_136_261)) { ($0 ^ UInt32($1)) &* 16_777_619 }
    }

    public var person: Person {
        switch self {
        case .lead(let look):
            Person.leads[look.face % Person.leads.count].wearing(Person.leadShirts[look.shirt % Person.leadShirts.count],
                                                                 hair: Person.leadHair[look.hair % Person.leadHair.count])
        case .general: .beatnik
        case .explore: .afro
        case .plan: .coder
        case .other(let shirt): Person.beatnik.wearing(Person.otherShirts[shirt % Person.otherShirts.count])
        }
    }
}

/// How a session's own agent looks: which of `Person.leads`, in which of `Person.leadHair` and
/// `Person.leadShirts`. As it stands, the session's own agent as it first was.
public struct LeadLook: Equatable, Codable {
    public var face = 0, hair = 0, shirt = 0
    public init(face: Int = 0, hair: Int = 0, shirt: Int = 0) {
        self.face = face
        self.hair = hair
        self.shirt = shirt
    }
}

/// A head and shoulders, twelve rows of twelve: computer people of 1969, each with glasses and
/// hair of their own. `.` is empty and every other letter a colour (`colour(_:)`): `o` an eye,
/// `m` the mouth, `s` skin, `h` hair, `c` the shirt and `C` its paler dye.
public struct Person: Equatable {
    public let rows: [String]
    /// Colours as 0xRRGGBB. The shirt is the person's own: it does not say the model.
    public let skin: UInt32, skinShade: UInt32, hair: UInt32, shirt: UInt32
    /// What an eye leaves behind when it shuts or turns: skin, or the glass in front of it.
    public let underEyes: Character

    /// The shirts of the types Claude Code does not ship. Not the general-purpose teal: those
    /// would pass for general-purpose agents.
    public static let otherShirts: [UInt32] = [0xD9B341, 0xE889B5, 0x8A9A4A, 0xB07A4A]
    /// The shirts of the sessions' own agents, the first the guru's own orange. No red: that is
    /// "needs you".
    public static let leadShirts: [UInt32] = [0xE07B39, 0xE5B630, 0x4FAE5A, 0x3FA7D9, 0xE0679F, 0x8C6BD9, 0x9CC43F]
    /// Their hair, and their beards with it: the guru's own brown first, then black, dark brown,
    /// auburn, ginger, blonde.
    public static let leadHair: [UInt32] = [0x7A5233, 0x2B2420, 0x4E3426, 0x8E3F22, 0xC0622A, 0xD8B26A]
    /// Who a session's own agent can be.
    public static let leads: [Person] = [.guru, .walrus, .engineer, .pearls]

    public func wearing(_ shirt: UInt32, hair: UInt32? = nil) -> Person {
        Person(rows: rows, skin: skin, skinShade: skinShade, hair: hair ?? self.hair, shirt: shirt, underEyes: underEyes)
    }

    /// Whether two colours are too close to tell apart where they meet, as a beard does the shirt
    /// under it: nearer than 70 in red, green and blue together.
    public static func close(_ one: UInt32, _ other: UInt32) -> Bool {
        let apart = [16, 8, 0].map { Double(Int((one >> $0) & 0xFF) - Int((other >> $0) & 0xFF)) }
        return apart.map { $0 * $0 }.reduce(0, +).squareRoot() < 70
    }

    /// A cell's colour as 0xRRGGBB, a dye's paler half already mixed toward white. The website
    /// draws its people from these same numbers.
    public func hex(_ cell: Character) -> UInt32? {
        let base: UInt32? = switch cell {
        case "s": skin
        case "S": skinShade
        case "h": hair
        case "c", "C": shirt
        case "o": 0x2B1D16  // an eye
        case "m": 0xA2473E  // the mouth
        case "M": 0x3A1414  // the mouth, open
        case "p": 0xF0918F  // a cheek
        case "w": 0xEFEFEF  // a collar, a pendant
        case "K": 0x1E1E1E  // black frames
        case "l": 0xD6E9F2  // clear glass
        case "T": 0xE0A030  // amber glass
        case "B": 0x6B3F1F  // tortoiseshell frames
        // What a person at work holds: `MascotView.hold`.
        case "q": 0xF4F1E6  // printout paper, the dots of a thought
        case "Q": 0xBFE0B5  // the printout's green bar
        case "x": 0x6A6A6A  // print on it
        case "z": 0xA0A0A0  // its sprocket holes
        case "k": 0xE8E0CC  // a key
        case "d": 0x5E5850  // the keyboard between keys
        case "v": 0xCFC6A8  // a terminal's case
        case "e": 0x0E2A12  // its screen
        case "g": 0x5BE37D  // output on it
        case "G": 0xC9A227  // a magnifying glass's rim
        case "L": 0xBFE3F0  // its glass
        case "n": 0x4A2E1A  // its handle
        case "r": 0xEFE6D0  // a telephone receiver, ivory
        case "R": 0xB8AE96  // its cord
        default: nil
        }
        guard let base else { return nil }
        return cell == "C" ? paler(base, by: 0.45) : base
    }

    public func colour(_ cell: Character) -> Color? {
        hex(cell).map(rgb)
    }

    /// The session's own agent: long hair, a full beard, round amber glasses, a tie-dyed shirt.
    public static let guru = Person(rows: [
        "............",
        "...hhhhhh...",
        "..hhhhhhhh..",
        ".hhsssssshh.",
        ".hsTTssTTsh.",
        ".hsTossoTsh.",
        ".hspsssspsh.",
        ".hhhhmmhhhh.",
        ".hhhhhhhhhh.",
        "..hhhhhhhh..",
        ".cCccwwccCc.",
        "ccCcCccCcCcc",
    ], skin: 0xF2C39B, skinShade: 0xD99B72, hair: 0x7A5233, shirt: 0xE07B39, underEyes: "T")

    /// A session's own agent: hair parted at the side, a walrus moustache and long sideburns,
    /// square black glasses, a shirt with a white collar.
    public static let walrus = Person(rows: [
        "............",
        "..hhhhhhh...",
        ".hhhhhhhhhh.",
        ".hhsssssshh.",
        ".hKKKKKKKKh.",
        ".hKolKKolKh.",
        ".hKKKssKKKh.",
        ".hshhhhhhsh.",
        ".hhhsmmshhh.",
        "...ssssss...",
        ".ccwwccwwcc.",
        "cccccccccccc",
    ], skin: 0xF2C39B, skinShade: 0xD99B72, hair: 0x4E3426, shirt: 0x3FA7D9, underEyes: "l")

    /// A session's own agent, from mission control: a flat-top, tortoiseshell glasses, a thin
    /// moustache, a sweater vest over a white shirt and a dark tie.
    public static let engineer = Person(rows: [
        "............",
        "..hhhhhhhh..",
        "..hhhhhhhh..",
        ".hssssssssh.",
        ".hBBBssBBBh.",
        ".hBolBBolBh.",
        ".sBBBssBBBs.",
        ".ssshhhhsss.",
        "..sssmmsss..",
        "...ssssss...",
        ".ccwwKKwwcc.",
        "ccccwKKwcccc",
    ], skin: 0xF2C39B, skinShade: 0xD99B72, hair: 0x4E3426, shirt: 0xE5B630, underEyes: "l")

    /// A session's own agent: short set curls, cat-eye glasses, a string of pearls.
    public static let pearls = Person(rows: [
        "............",
        "..hhhhhhhh..",
        ".hhhhhhhhhh.",
        ".KhsssssshK.",
        ".KKKKssKKKK.",
        ".hlolsslolh.",
        ".hsKKssKKsh.",
        ".hspsssspsh.",
        "..sssmmsss..",
        "...ssssss...",
        ".ccwcwwcwcc.",
        "cccccccccccc",
    ], skin: 0x7A4A30, skinShade: 0x5E3722, hair: 0x2B2420, shirt: 0xE0679F, underEyes: "l")

    /// general-purpose, and in other shirts every type Claude Code does not ship: browline
    /// glasses, a goatee, a turtleneck.
    public static let beatnik = Person(rows: [
        "............",
        "...hhhhhh...",
        "..hhhhhhhh..",
        "..hhhssssh..",
        "..KKKssKKK..",
        "..ssossoss..",
        ".sssossosss.",
        "..spssssps..",
        "..sssmmsss..",
        "...shhhhs...",
        "..cccccccc..",
        "cccccccccccc",
    ], skin: 0xC98D5E, skinShade: 0xA8703F, hair: 0x5A4636, shirt: 0x3FB3A8, underEyes: "s")

    /// Explore: an afro that stops at her ears, big round glasses.
    public static let afro = Person(rows: [
        "...hhhhhh...",
        ".hhhhhhhhhh.",
        "hhhhhhhhhhhh",
        "hhKKKssKKKhh",
        "hKlolKKlolKh",
        "hKlllKKlllKh",
        ".hKKKssKKKh.",
        "..sssmmsss..",
        "...ssssss...",
        "..cccSSccc..",
        ".cCccwwccCc.",
        "ccCcCccCcCcc",
    ], skin: 0x8D5A3B, skinShade: 0x6E4329, hair: 0x5C4033, shirt: 0xA77BD9, underEyes: "l")

    /// Plan: long hair, thick black glasses, a cardigan over a white collar.
    public static let coder = Person(rows: [
        "............",
        "...hhhhhh...",
        "..hhhhhhhh..",
        ".hKKKKKKKKh.",
        ".hKlollolKh.",
        ".hKlollolKh.",
        ".hKKKssKKKh.",
        ".hsssmmsssh.",
        ".hhsssssshh.",
        ".hcwwSSwwch.",
        ".ccccwwcccc.",
        "cccccwwccccc",
    ], skin: 0xF2C39B, skinShade: 0xD99B72, hair: 0x9A5B35, shirt: 0x5B9BD5, underEyes: "l")
}

/// `hex` taken `amount` of the way toward white, each channel rounded to a whole step.
public func paler(_ hex: UInt32, by amount: Double) -> UInt32 {
    [16, 8, 0].reduce(UInt32(0)) { mixed, shift in
        let value = Double((hex >> UInt32(shift)) & 0xFF)
        return mixed | UInt32((value + (255 - value) * amount).rounded()) << UInt32(shift)
    }
}

public func rgb(_ hex: UInt32) -> Color {
    Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
}

extension Person {
    /// Dim while quiet, fainter still once done, in its own colours: who it was still shows.
    /// Under Reduce Motion nothing moves, and this with the eyes has to tell the three apart.
    public static func fade(_ status: AgentStatus) -> Double {
        switch status {
        case .quiet: 0.5
        case .done: 0.4
        case .working, .needsYou: 1
        }
    }

    /// The person's cells for one moment. `callsOut`: mouth open and a hand up, which `wave`
    /// moves between two places. `blink` shuts every eye.
    public func posed(status: AgentStatus, callsOut: Bool, blink: Bool, wave: Int) -> [[Character]] {
        var cells = rows.map(Array.init)
        let eyes = cells.indices.flatMap { y in cells[y].indices.filter { cells[y][$0] == "o" }.map { (y, $0) } }
        let under = underEyes
        if blink {
            for (y, x) in eyes { cells[y][x] = under }
        } else if status == .done {
            // Asleep, the upper row of each eye closes and a line is left. An eye one cell tall shuts.
            let top = eyes.map(\.0).min()
            for (y, x) in eyes where y == top { cells[y][x] = under }
        } else if status == .quiet {
            // It looks aside.
            Self.turnEyes(&cells, by: 1, under: under)
        }
        if callsOut {
            if let mouth = cells.firstIndex(where: { $0.contains("m") }), mouth + 1 < cells.count {
                for x in cells[mouth].indices where cells[mouth][x] == "m" {
                    cells[mouth][x] = "M"
                    cells[mouth + 1][x] = "M"
                }
            }
            // A hand up on the left, clear of the dot at the right corner, and the arm under it.
            let hand = wave % 2 == 0 ? 3 : 2
            for y in hand...(hand + 1) { cells[y][0] = "s"; cells[y][1] = "s" }
            for y in (hand + 2)...10 { cells[y][0] = "c" }
        }
        return cells
    }

    /// Every eye one cell to the side, as far as its glasses or face leave room to turn.
    public static func turnEyes(_ cells: inout [[Character]], by step: Int, under: Character) {
        let eyes = cells.indices.flatMap { y in cells[y].indices.filter { cells[y][$0] == "o" }.map { (y, $0) } }
        for (y, x) in eyes where cells[y].indices.contains(x + step) && cells[y][x + step] == under {
            cells[y][x] = under
            cells[y][x + step] = "o"
        }
    }
}

/// Rows of cells, each its own colour or none, `size` wide: a mascot's square, or the logo's band.
public struct Pixels: View {
    let cells: [[Character]]
    let size: CGFloat
    let colour: (Character) -> Color?
    public init(cells: [[Character]], size: CGFloat, colour: @escaping (Character) -> Color?) {
        self.cells = cells
        self.size = size
        self.colour = colour
    }
    @Environment(\.displayScale) private var scale

    public var body: some View {
        Canvas { graphics, canvasSize in
            let cell = canvasSize.width / CGFloat(columns)
            // Edges on whole device pixels: cells of a fractional size left hairlines between them.
            let snap = { (value: CGFloat) in (value * scale).rounded() / scale }
            for (y, row) in cells.enumerated() {
                for (x, letter) in row.enumerated() {
                    guard let colour = colour(letter) else { continue }
                    let left = snap(CGFloat(x) * cell), top = snap(CGFloat(y) * cell)
                    let rect = CGRect(x: left, y: top, width: snap(CGFloat(x + 1) * cell) - left, height: snap(CGFloat(y + 1) * cell) - top)
                    graphics.fill(Path(rect), with: .color(colour))
                }
            }
        }
        .frame(width: size, height: size * CGFloat(cells.count) / CGFloat(columns))
    }

    private var columns: Int { max(1, cells.first?.count ?? 1) }
}

