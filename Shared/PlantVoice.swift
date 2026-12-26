import Foundation

/// 식물이 말풍선으로 하는 한마디
///
/// 듀오링고 캐릭터는 음성의 음소(소리 단위)마다 입 모양(viseme)을 맞춰 말해요.
/// 초록책장은 소리를 내지 않는 대신, 말풍선 글자가 한 자씩 나오는 동안 한글 모음에 맞춰 입 모양을 바꿔요.
/// 한글은 글자 안에 소리(초성·중성·종성)가 들어 있어서, 따로 분석기 없이 글자만 보고 입 모양을 정할 수 있어요.
struct PlantSpeech: Equatable {
    var text: String
    /// 말을 시작하는 때
    var start: Date
    /// 글자 하나에 걸리는 시간(초)
    var perSyllable: Double = 0.07
    /// 같은 말을 다시 해도 처음부터 시작하도록 새로 만들어요.
    var id = UUID()

    init(_ text: String, start: Date = .now, perSyllable: Double = 0.07) {
        self.text = text
        self.start = start
        self.perSyllable = perSyllable
    }

    /// 이미 다 한 말로 (말풍선만 조용히 바꿀 때)
    static func silent(_ text: String) -> PlantSpeech {
        PlantSpeech(text, start: .distantPast)
    }

    // MARK: 타임라인

    /// 글자 하나가 화면에 나오고 입 모양을 정하는 구간
    struct Beat: Equatable {
        /// 말을 시작한 뒤 이 글자가 나오는 때(초)
        var at: Double
        /// 이 글자를 말하는 동안의 입 모양 (앞부분 → 뒷부분)
        var shapes: [(viseme: Viseme, until: Double)]

        static func == (lhs: Beat, rhs: Beat) -> Bool {
            lhs.at == rhs.at && lhs.shapes.map(\.viseme) == rhs.shapes.map(\.viseme)
        }
    }

    /// 글자마다의 박자. 띄어쓰기는 짧게, 문장부호는 길게 쉬어요.
    var beats: [Beat] {
        var t = 0.0
        var result: [Beat] = []
        for ch in text {
            let unit = perSyllable
            if ch == " " || ch == "\n" {
                result.append(Beat(at: t, shapes: [(.rest, t + unit * 0.6)]))
                t += unit * 0.6
                continue
            }
            if "…,.!?~".contains(ch) {
                let pause = ch == "," ? unit * 2 : unit * 3
                result.append(Beat(at: t, shapes: [(.rest, t + pause)]))
                t += pause
                continue
            }
            let parts = Viseme.parts(of: ch)
            var shapes: [(Viseme, Double)] = []
            var cursor = t
            if parts.closedStart {
                cursor += unit * 0.25
                shapes.append((.closed, cursor))
            }
            let vowelEnd = t + unit * (parts.closedEnd ? 0.75 : 1)
            shapes.append((parts.vowel, vowelEnd))
            if parts.closedEnd { shapes.append((.closed, t + unit)) }
            result.append(Beat(at: t, shapes: shapes))
            t += unit
        }
        return result
    }

    /// 말이 다 끝나는 데 걸리는 시간(초)
    var duration: Double {
        guard let last = beats.last else { return 0 }
        return last.shapes.last?.until ?? last.at
    }

    /// date에 말하는 중인지
    func isSpeaking(at date: Date) -> Bool {
        let e = date.timeIntervalSince(start)
        return e >= 0 && e < duration
    }

    /// date까지 화면에 나온 글자 수
    func revealedCount(at date: Date) -> Int {
        let e = date.timeIntervalSince(start)
        guard e >= 0 else { return 0 }
        guard e < duration else { return text.count }
        return beats.filter { $0.at <= e }.count
    }

    /// date의 입 모양 (벌림·동그람·옆으로 넓음, 0...1). 앞뒤 입 모양을 0.04초 동안 섞어 툭툭 끊기지 않게 해요.
    func mouth(at date: Date) -> Viseme.Mouth {
        let e = date.timeIntervalSince(start)
        guard e >= 0, e < duration else { return .rest }
        // 모든 입 모양을 (끝나는 때, 모양) 한 줄로 펼쳐요.
        var flat: [(start: Double, end: Double, mouth: Viseme.Mouth)] = []
        for beat in beats {
            var s = beat.at
            for shape in beat.shapes {
                flat.append((s, shape.until, shape.viseme.mouth))
                s = shape.until
            }
        }
        guard let index = flat.firstIndex(where: { e < $0.end }) else { return .rest }
        let current = flat[index]
        let blend = 0.04
        if index > 0, e - current.start < blend {
            let previous = flat[index - 1].mouth
            let q = (e - current.start) / blend
            return previous.mixed(with: current.mouth, q)
        }
        return current.mouth
    }
}

/// 입 모양 여섯 가지
enum Viseme: Equatable {
    /// 쉼 — 띄어쓰기, 문장부호, 말이 끝났을 때
    case rest
    /// 아 — ㅏ ㅑ ㅐ ㅒ ㅘ ㅙ (크게 벌림)
    case a
    /// 어 — ㅓ ㅕ ㅔ ㅖ ㅝ ㅞ (중간)
    case eo
    /// 오·우 — ㅗ ㅛ ㅜ ㅠ ㅚ ㅟ (동그랗게)
    case o
    /// 이·으 — ㅡ ㅢ ㅣ (옆으로)
    case i
    /// 다문 입 — 초성·받침 ㅁ ㅂ ㅃ ㅍ
    case closed

    struct Mouth: Equatable {
        var open: Double
        var round: Double
        var wide: Double

        static let rest = Mouth(open: 0, round: 0, wide: 0)

        func mixed(with other: Mouth, _ q: Double) -> Mouth {
            Mouth(open: open + (other.open - open) * q,
                  round: round + (other.round - round) * q,
                  wide: wide + (other.wide - wide) * q)
        }
    }

    var mouth: Mouth {
        switch self {
        case .rest: Mouth(open: 0, round: 0, wide: 0)
        case .a: Mouth(open: 0.85, round: 0, wide: 0.2)
        case .eo: Mouth(open: 0.6, round: 0.25, wide: 0)
        case .o: Mouth(open: 0.5, round: 0.9, wide: 0)
        case .i: Mouth(open: 0.22, round: 0, wide: 1)
        case .closed: Mouth(open: 0, round: 0.15, wide: 0)
        }
    }

    /// 한 글자의 입 모양 — 모음, 그리고 앞뒤로 입을 다무는지
    static func parts(of ch: Character) -> (vowel: Viseme, closedStart: Bool, closedEnd: Bool) {
        guard let scalar = ch.unicodeScalars.first else { return (.eo, false, false) }
        let v = scalar.value
        // 완성형 한글 음절: 0xAC00 + (초성 × 21 + 중성) × 28 + 종성
        if (0xAC00...0xD7A3).contains(v) {
            let index = Int(v - 0xAC00)
            let initial = index / (21 * 28)
            let medial = (index % (21 * 28)) / 28
            let final = index % 28
            // 초성 ㅁ(6) ㅂ(7) ㅃ(8) ㅍ(17), 받침 ㅁ(16) ㅂ(17) ㅍ(26)
            let closedStart = [6, 7, 8, 17].contains(initial)
            let closedEnd = [16, 17, 26].contains(final)
            return (vowel(medial: medial), closedStart, closedEnd)
        }
        // 낱자 모음(ㅏ…ㅣ)이나 'ㅋㅋ' 같은 낱자 자음
        if (0x314F...0x3163).contains(v) { return (vowel(medial: Int(v - 0x314F)), false, false) }
        if [0x3141, 0x3142, 0x3143, 0x314D].contains(v) { return (.closed, false, false) }
        if (0x3131...0x314E).contains(v) { return (.i, false, false) }
        // 영문·숫자 등은 중간으로
        return (.eo, false, false)
    }

    /// 중성 번호(0 = ㅏ … 20 = ㅣ)를 입 모양으로
    private static func vowel(medial: Int) -> Viseme {
        switch medial {
        case 0, 1, 2, 3, 9, 10: .a          // ㅏ ㅐ ㅑ ㅒ ㅘ ㅙ
        case 4, 5, 6, 7, 14, 15: .eo        // ㅓ ㅔ ㅕ ㅖ ㅝ ㅞ
        case 8, 11, 12, 13, 16, 17: .o      // ㅗ ㅚ ㅛ ㅜ ㅟ ㅠ
        default: .i                          // ㅡ ㅢ ㅣ
        }
    }
}
