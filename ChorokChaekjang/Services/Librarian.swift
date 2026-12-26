import Foundation
import SwiftData

/// 칸을 책장에 꽂고, 편지를 맡기고, 권을 닫는 규칙을 한곳에 모았어요.
///
/// - 한 칸은 지금 채우는 권의 다음 자리에 꽂혀요. 들여다볼 때마다 한 칸이고(주 단위 제한 없음), 쉬다 돌아와도 빈칸이 생기지 않아요.
/// - 권은 4칸이 차거나, 그 권과 함께 맡긴 편지를 열면 닫혀요.
/// - 닫힌 뒤의 첫 칸(보통 편지 답장)이 다음 권의 첫 칸이 돼요.
@MainActor
enum Librarian {
    struct Shelved {
        let entry: Entry
        let book: Book
        /// 이 칸으로 권이 완성됐는지
        let completed: Bool
    }

    @discardableResult
    static func shelve(context: ModelContext, photo: Data?, emotion: Emotion, plantMoodID: String = "",
                       care: [PlantCare] = [],
                       line: String = "", question: QuestionCard? = nil, questionText: String = "",
                       kind: Entry.Kind, now: Date) -> Shelved {
        let books = (try? context.fetch(FetchDescriptor<Book>())) ?? []
        let book: Book
        if let latest = books.max(by: { $0.number < $1.number }), latest.isOpen {
            book = latest
        } else {
            book = Book(number: (books.map(\.number).max() ?? 0) + 1, startedAt: now)
            context.insert(book)
        }

        let number = book.number
        let filled = (try? context.fetchCount(FetchDescriptor<Entry>(predicate: #Predicate { $0.bookNumber == number }))) ?? 0
        let entry = Entry(date: now, photoData: photo, emotion: emotion, plantMoodID: plantMoodID,
                          line: line.trimmingCharacters(in: .whitespacesAndNewlines),
                          questionID: question?.id ?? "", questionText: questionText,
                          bookNumber: number, slot: filled + 1, kind: kind)
        entry.careRaw = PlantCare.encode(care)
        context.insert(entry)

        let completed = entry.slot >= Cycle.slotsPerBook
        if completed { book.completedAt = now }
        try? context.save()
        return Shelved(entry: entry, book: book, completed: completed)
    }

    /// 편지를 봉인해 식물에게 맡겨요.
    @discardableResult
    static func seal(context: ModelContext, starter: String, body: String, bookNumber: Int, now: Date) -> Letter {
        let count = (try? context.fetchCount(FetchDescriptor<Letter>(predicate: #Predicate { !$0.isFarewell }))) ?? 0
        let letter = Letter(number: count + 1, starter: starter,
                            body: body.trimmingCharacters(in: .whitespacesAndNewlines),
                            writtenAt: now, arrivesAt: Cycle.arrival(writtenAt: now), bookNumber: bookNumber)
        context.insert(letter)
        try? context.save()
        return letter
    }

    /// 편지를 열어요. 그 편지와 함께 시작한 권이 아직 열려 있으면 닫혀요.
    static func open(_ letter: Letter, context: ModelContext, now: Date) {
        if letter.openedAt == nil { letter.openedAt = now }
        let number = letter.bookNumber
        let books = (try? context.fetch(FetchDescriptor<Book>(predicate: #Predicate { $0.number == number }))) ?? []
        for book in books where book.isOpen { book.completedAt = now }
        try? context.save()
    }

    /// 답장을 마쳤거나, 답장 없이 닫아요.
    static func close(_ letter: Letter, replied: Bool, context: ModelContext, now: Date) {
        letter.closedAt = now
        letter.hasReply = replied
        try? context.save()
    }

    /// 식물이 떠났을 때 — 마지막 권을 닫고, 책장은 그대로 남겨요.
    static func closeLastBook(plant: Plant, context: ModelContext, now: Date) {
        plant.status = .left
        plant.leftAt = now
        let books = (try? context.fetch(FetchDescriptor<Book>())) ?? []
        for book in books where book.isOpen { book.completedAt = now }
        try? context.save()
    }
}
