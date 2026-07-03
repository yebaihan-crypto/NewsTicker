import Foundation

struct NewsItem: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var title: String
    var author: String?
    
    var displayAttr: AttributedString {
        var titleAttr = AttributedString(title)
        titleAttr.font = .system(size: 16, weight: .bold, design: .default)
        titleAttr.foregroundColor = .white
        
        guard let author = author, !author.isEmpty else { return titleAttr }
        
        var dashStr = AttributedString(" ｜ ")
        dashStr.font = .system(size: 15, weight: .medium)
        dashStr.foregroundColor = .white.opacity(0.3)
        
        var authorAttr = AttributedString(author)
        // 极简低调的灰色
        authorAttr.font = .system(size: 14, weight: .regular, design: .default)
        authorAttr.foregroundColor = .white.opacity(0.55) // 低调灰
        
        var result = AttributedString()
        result.append(titleAttr)
        result.append(dashStr)
        result.append(authorAttr)
        return result
    }
}

final class ProgressState: ObservableObject, @unchecked Sendable {
    @Published var hasLoadedAny = false
    @Published var totalCount = 0
    @Published var processedCount = 0
}
