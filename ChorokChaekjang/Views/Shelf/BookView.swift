import SwiftUI
import SwiftData

/// 책 펼치기
/// - 칸이 하나라도 있는 권: 표지 → 펼침 → 한 주씩 넘겨 보는 책 (BookReader)
/// - 아주 큰 글씨: 표지(그 권의 식물 사진들), 주차별 사진·마음·한 줄을 한 화면에 이어서
struct BookView: View {
    let plant: Plant
    let bookNumber: Int

    @Environment(\.modelContext) private var context
    @Query private var books: [Book]
    @Query private var entries: [Entry]
    @Query private var letters: [Letter]
    @AppStorage(AppClock.offsetKey) private var clockOffset = 0.0
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var editingTitle = false
    @State private var draftTitle = ""

    init(plant: Plant, bookNumber: Int) {
        self.plant = plant
        self.bookNumber = bookNumber
        _books = Query(filter: #Predicate<Book> { $0.number == bookNumber })
        _entries = Query(filter: #Predicate<Entry> { $0.bookNumber == bookNumber }, sort: \Entry.slot)
        _letters = Query(filter: #Predicate<Letter> { $0.bookNumber == bookNumber && !$0.isFarewell })
    }

    private var book: Book? { books.first }
    private var title: String { book?.title(plantName: plant.name) ?? "" }
    private var readLetter: Letter? { letters.first { $0.openedAt != nil } }
    private var sealedLetter: Letter? { letters.first { $0.openedAt == nil } }

    var body: some View {
        Group {
            if let book, !entries.isEmpty, !dynamicTypeSize.isAccessibilitySize {
                BookReader(plant: plant, book: book, entries: entries, letters: letters)
            } else {
                list
            }
        }
        .background(PaperBackground())
        .navigationTitle("\(bookNumber)권")
        .toolbar(.hidden, for: .tabBar)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("제목 고치기", systemImage: "pencil") {
                    draftTitle = title
                    editingTitle = true
                }
            }
        }
        .alert("책 제목", isPresented: $editingTitle) {
            TextField("제목", text: $draftTitle)
            Button("저장") {
                book?.customTitle = draftTitle
                try? context.save()
            }
            Button("자동 제목으로") {
                book?.customTitle = ""
                try? context.save()
            }
            Button("취소", role: .cancel) {}
        }
    }

    // MARK: 이어 보기 (아주 큰 글씨)
    private var list: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                cover
                    .padding(.bottom, 26)

                ForEach(entries) { entry in
                    Rule()
                    page(entry)
                        .padding(.vertical, 22)
                }
                Rule()

                if let readLetter {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionLabel("이 권과 함께 맡겼던 편지 · \(DateText.monthDay(readLetter.arrivesAt)) 도착")
                        LetterSheet {
                            Text(readLetter.fullText)
                                .font(Typo.letter)
                                .foregroundStyle(Palette.text)
                                .lineSpacing(8)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.top, 24)
                } else if let sealedLetter {
                    Text("이 권과 함께 맡긴 편지는 \(DateText.short(sealedLetter.arrivesAt))에 와요.")
                        .font(Typo.body)
                        .foregroundStyle(Palette.textSecondary)
                        .padding(.top, 20)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 36)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: 표지
    private var cover: some View {
        VStack(alignment: .leading, spacing: 18) {
            CoverCollage(entries: entries)
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(Typo.display)
                    .tracking(Tracking.display)
                    .foregroundStyle(Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if let book {
                    Text(book.isOpen
                         ? "\(DateText.monthDay(book.startedAt))부터 · \(entries.count)번째 칸까지"
                         : "\(DateText.monthDay(book.startedAt)) – \(DateText.monthDay(book.completedAt ?? book.startedAt)) · \(entries.count)칸")
                        .font(Typo.body)
                        .foregroundStyle(Palette.textSecondary)
                }
            }
        }
    }

    // MARK: 한 칸
    private func page(_ entry: Entry) -> some View {
        HStack(alignment: .top, spacing: 18) {
            PhotoPrint(data: entry.photoData, id: entry.persistentModelID, width: 118,
                       fallback: entry.emotion.group.wash, tilt: entry.slot.isMultiple(of: 2) ? 1.5 : -1.5, border: 4)
            VStack(alignment: .leading, spacing: 8) {
                SectionLabel("\(entry.slot)번째 칸 · \(DateText.short(entry.date))")
                EmotionTag(emotion: entry.emotion)
                if let mood = entry.plantMood {
                    Text(Copy.plantMoodSentence(plant.name, mood))
                        .font(Typo.body)
                        .foregroundStyle(Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !entry.line.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        if !entry.questionText.isEmpty {
                            Text(entry.questionText)
                                .font(Typo.caption)
                                .foregroundStyle(Palette.textSecondary)
                        }
                        Text(entry.line)
                            .font(Typo.letter)
                            .foregroundStyle(Palette.text)
                            .lineSpacing(5)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
                }
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

/// 표지 — 그 권의 식물 사진을 한 장의 인화지에 나란히
struct CoverCollage: View {
    let entries: [Entry]

    private var photos: [Entry] { Array(entries.filter { $0.photoData != nil }.prefix(4)) }
    private var columns: Int { photos.count == 4 ? 2 : max(photos.count, 1) }

    var body: some View {
        if photos.isEmpty {
            Spines(emotions: entries.map(\.emotion), spineWidth: 26, height: 120)
        } else {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: columns), spacing: 3) {
                ForEach(photos) { entry in
                    Color.clear
                        .aspectRatio(PhotoPrint.aspect, contentMode: .fit)
                        .overlay {
                            StoredPhoto(data: entry.photoData, id: entry.persistentModelID, maxPoints: 260) {
                                entry.emotion.group.wash
                            }
                        }
                        .clipped()
                }
            }
            .padding(7)
            .background(Palette.print)
            .shadow(color: .black.opacity(0.16), radius: 6, y: 2)
            .frame(maxWidth: photos.count == 1 ? 200 : (photos.count == 4 ? 290 : .infinity))
            .rotationEffect(.degrees(-1))
            .accessibilityLabel("표지, 식물 사진 \(photos.count)장")
        }
    }
}
