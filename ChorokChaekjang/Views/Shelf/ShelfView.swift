import SwiftUI
import SwiftData

/// 책장 — 한 칸 = 한 번의 들여다보기, 4칸 = 한 권. 책등은 그때 고른 감정 카드의 색이에요.
struct ShelfView: View {
    let plant: Plant

    @Query(sort: \Book.number) private var books: [Book]
    @Query(sort: \Entry.date) private var entries: [Entry]
    @Query private var letters: [Letter]
    @AppStorage(AppClock.offsetKey) private var clockOffset = 0.0
    @State private var showFarewell = false

    private let perShelf = 3
    private var now: Date { AppClock.now }
    private var sealedLetter: Letter? {
        letters.first { $0.closedAt == nil && !$0.isFarewell && !$0.hasArrived(now: now) }
    }
    private var farewell: Letter? { letters.first { $0.isFarewell } }

    private func entries(of book: Book) -> [Entry] {
        entries.filter { $0.bookNumber == book.number }.sorted { $0.slot < $1.slot }
    }

    /// 한 선반에 세 권씩
    private var shelves: [[Book]] {
        stride(from: 0, to: books.count, by: perShelf).map { Array(books[$0..<min($0 + perShelf, books.count)]) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Question("\(plant.name)의 책장")
                        .padding(.bottom, 18)

                    // 식물이 떠나며 남긴 마지막 편지 — 다른 편지들(권마다 꽂힌 편지)과 떨어져, 책장 맨 위에 따로 놓여요.
                    if let farewell {
                        FarewellLetterCard(plantName: plant.name, letter: farewell) { showFarewell = true }
                            .padding(.bottom, 26)
                    }

                    ForEach(Array(shelves.enumerated()), id: \.offset) { index, shelf in
                        shelfRow(shelf, isLast: index == shelves.count - 1)
                            .padding(.bottom, 26)
                    }

                    Rule()
                    ForEach(books.reversed()) { book in
                        let filled = entries(of: book)
                        NavigationLink(value: BookRoute(number: book.number)) {
                            row(title: book.title(plantName: plant.name),
                                detail: "\(book.number)권 · \(span(of: filled)) · \(book.isOpen ? "\(filled.count)번째 칸까지" : "\(filled.count)칸")")
                        }
                        .buttonStyle(PressableStyle(scale: 0.98))
                        Rule()
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 12)
                .padding(.bottom, 32)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .background(PaperBackground())
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: BookRoute.self) { route in
                BookView(plant: plant, bookNumber: route.number)
            }
            .sheet(isPresented: $showFarewell) {
                if let farewell { FarewellView(plant: plant, letter: farewell) }
            }
        }
    }

    // MARK: 선반 한 줄
    private func shelfRow(_ shelf: [Book], isLast: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .bottom, spacing: 14) {
                ForEach(shelf) { book in
                    NavigationLink(value: BookRoute(number: book.number)) {
                        bookArt(book)
                    }
                    .buttonStyle(PressableStyle())
                    .accessibilityLabel("\(book.title(plantName: plant.name)), \(book.number)권, \(book.isOpen ? "채우는 중" : "완성")")
                }
                if isLast, let sealedLetter {
                    Envelope()
                        .frame(width: 58)
                        .rotationEffect(.degrees(-9), anchor: .bottomLeading)
                        .padding(.leading, 6)
                        .accessibilityHidden(false)
                        .accessibilityLabel(Copy.letterCountdown(days: Cycle.daysUntil(sealedLetter.arrivesAt, from: now)))
                }
                Spacer(minLength: 0)
            }
            .frame(height: 128, alignment: .bottom)
            .padding(.horizontal, 10)
            ShelfPlank()
            if isLast, let sealedLetter {
                Text(Copy.letterCountdown(days: Cycle.daysUntil(sealedLetter.arrivesAt, from: now)))
                    .font(Typo.caption)
                    .foregroundStyle(Palette.textSecondary)
                    .padding(.top, 8)
                    .accessibilityHidden(true)
            }
        }
    }

    /// 책 한 권 — 칸마다 책등 하나. 완성된 권에는 권 번호를 적은 종이 띠가 둘려 있어요.
    private func bookArt(_ book: Book) -> some View {
        let filled = entries(of: book)
        return Spines(emotions: filled.map(\.emotion), spineWidth: 18, height: 116)
            .overlay(alignment: .bottom) {
                if !book.isOpen {
                    Text("\(book.number)")
                        .font(.caption.weight(.bold).monospacedDigit())
                        // 종이 띠는 밤에도 밝아서, 글씨는 늘 먹색으로 둬요.
                        .foregroundStyle(Color(hex: 0x1D2621))
                        .frame(maxWidth: .infinity, minHeight: 20)
                        .background(Palette.print)
                        .padding(.bottom, 26)
                }
            }
            // 채우는 중인 권은 살짝 기대어 있어요.
            .rotationEffect(.degrees(book.isOpen ? 5 : 0), anchor: .bottomLeading)
            .padding(.trailing, book.isOpen ? 10 : 0)
    }

    private func row(title: String, detail: String) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(Typo.headline)
                    .foregroundStyle(Palette.text)
                    .multilineTextAlignment(.leading)
                Text(detail)
                    .font(Typo.caption)
                    .foregroundStyle(Palette.textSecondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Palette.textTertiary)
        }
        .frame(minHeight: 60)
        .contentShape(Rectangle())
    }

    private func span(of entries: [Entry]) -> String {
        guard let first = entries.first?.date, let last = entries.last?.date else { return "" }
        let a = DateText.monthDay(first), b = DateText.monthDay(last)
        return a == b ? a : "\(a) – \(b)"
    }
}

struct BookRoute: Hashable {
    let number: Int
}

/// 마지막 편지 카드 — 따뜻한 편지지 색 카드에 봉인된 봉투, 편지의 첫 줄. 조용하지만 책장에서 가장 먼저 눈에 들어와요.
private struct FarewellLetterCard: View {
    let plantName: String
    let letter: Letter
    var action: () -> Void

    private var firstLine: String {
        letter.body.split(separator: "\n", omittingEmptySubsequences: true).first.map(String.init) ?? ""
    }

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("마지막 편지 · \(DateText.full(letter.writtenAt))")
                        .font(Typo.label)
                        .foregroundStyle(Palette.accent)
                    Text("\(Josa.attach(plantName, "이", "가")) 남기고 간 편지")
                        .font(Typo.title)
                        .tracking(Tracking.title)
                        .foregroundStyle(Palette.text)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(firstLine)
                        .font(Typo.letter)
                        .foregroundStyle(Palette.textSecondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    HStack(spacing: 4) {
                        Text("펼쳐 읽기")
                        Image(systemName: "chevron.right")
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.brand)
                    .padding(.top, 2)
                }
                Spacer(minLength: 0)
                // 봉인된 봉투와, 그 위에 눌러 둔 잎 하나
                ZStack(alignment: .topTrailing) {
                    Envelope(seal: Palette.accent)
                        .frame(width: 84, height: 58)
                        .shadow(color: .black.opacity(0.12), radius: 3, y: 2)
                    Image(systemName: "leaf.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(Palette.leaf)
                        .rotationEffect(.degrees(30))
                        .offset(x: 4, y: -8)
                }
                .rotationEffect(.degrees(-6))
                .padding(.trailing, 4)
            }
            .padding(18)
            .chunky(RoundedRectangle(cornerRadius: 18, style: .continuous),
                    face: Palette.paper, edge: Palette.sand, depth: 4, stroke: Palette.sand.opacity(0.7))
        }
        .buttonStyle(PressableStyle(scale: 0.98))
        .accessibilityLabel("\(Josa.attach(plantName, "이", "가")) 남기고 간 마지막 편지, \(DateText.full(letter.writtenAt))")
        .accessibilityHint("펼쳐 읽기")
    }
}
