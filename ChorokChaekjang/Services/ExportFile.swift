import Foundation

/// 기기를 바꿀 때를 대비한 내보내기. 기록(JSON)과 사진을 한 폴더에 담아 공유해요.
struct ExportFile: Identifiable {
    let id = UUID()
    let urls: [URL]

    private struct Page: Codable {
        let book: Int
        let slot: Int
        let date: Date
        let emotion: String
        let emotionGroup: String
        let plantMood: String
        /// 오늘 해 준 돌봄
        let care: [String]
        let question: String
        let line: String
        let photoFile: String?
    }

    private struct Mail: Codable {
        let number: Int
        let writtenAt: Date
        let arrivesAt: Date
        let openedAt: Date?
        let replied: Bool
        let text: String
    }

    private struct Volume: Codable {
        let number: Int
        let title: String
        let startedAt: Date
        let completedAt: Date?
    }

    private struct Export: Codable {
        let app: String
        let exportedAt: Date
        let plantName: String
        let registeredAt: Date
        let books: [Volume]
        let pages: [Page]
        let letters: [Mail]
    }

    @MainActor
    static func make(plant: Plant, entries: [Entry], letters: [Letter], books: [Book]) -> ExportFile? {
        let folder = URL.temporaryDirectory.appending(path: "초록책장_내보내기", directoryHint: .isDirectory)
        try? FileManager.default.removeItem(at: folder)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        } catch {
            return nil
        }

        var urls: [URL] = []
        var pages: [Page] = []
        for entry in entries.sorted(by: { $0.date < $1.date }) {
            var photoFile: String?
            if let data = entry.photoData {
                let name = "\(entry.bookNumber)권_\(entry.slot)칸.jpg"
                let url = folder.appending(path: name)
                if (try? data.write(to: url, options: .atomic)) != nil {
                    photoFile = name
                    urls.append(url)
                }
            }
            pages.append(Page(book: entry.bookNumber, slot: entry.slot, date: entry.date,
                              emotion: entry.emotion.label, emotionGroup: entry.emotion.group.label,
                              plantMood: entry.plantMood?.text ?? "", care: entry.care.map(\.label),
                              question: entry.questionText,
                              line: entry.line, photoFile: photoFile))
        }

        let export = Export(
            app: "초록책장",
            exportedAt: .now,
            plantName: plant.name,
            registeredAt: plant.createdAt,
            books: books.sorted { $0.number < $1.number }.map {
                Volume(number: $0.number, title: $0.title(plantName: plant.name),
                       startedAt: $0.startedAt, completedAt: $0.completedAt)
            },
            pages: pages,
            letters: letters.sorted { $0.writtenAt < $1.writtenAt }.map {
                Mail(number: $0.number, writtenAt: $0.writtenAt, arrivesAt: $0.arrivesAt,
                     openedAt: $0.openedAt, replied: $0.hasReply, text: $0.fullText)
            }
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(export) else { return nil }
        let json = folder.appending(path: "초록책장_기록.json")
        guard (try? data.write(to: json, options: .atomic)) != nil else { return nil }
        return ExportFile(urls: [json] + urls)
    }
}
