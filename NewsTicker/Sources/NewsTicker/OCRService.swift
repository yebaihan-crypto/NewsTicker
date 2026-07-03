import Foundation
import Vision
import AppKit

enum OCRService {
    
    static func recognize(imageURL: URL, completion: @escaping @Sendable ([NewsItem]) -> Void) {
        guard let image = NSImage(contentsOf: imageURL),
              let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            DispatchQueue.main.async { completion([]) }
            return
        }
        
        DispatchQueue.global(qos: .userInitiated).async {
            let request = VNRecognizeTextRequest { request, error in
                guard let observations = request.results as? [VNRecognizedTextObservation] else {
                    DispatchQueue.main.async { completion([]) }
                    return
                }
                
                // Sort top to bottom (macOS Vision Y coordinates go from bottom to top, so higher Y is higher on screen)
                let sorted = observations.sorted { $0.boundingBox.minY > $1.boundingBox.minY }
                
                var lineData: [(text: String, y: CGFloat, h: CGFloat)] = []
                for obs in sorted {
                    if let text = obs.topCandidates(1).first?.string.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty {
                        lineData.append((text: text, y: obs.boundingBox.minY, h: obs.boundingBox.height))
                    }
                }
                
                let newsItems = parseWeChatHistory(lines: lineData)
                DispatchQueue.main.async {
                    completion(newsItems)
                }
            }
            
            request.recognitionLevel = .accurate
            request.recognitionLanguages = ["zh-Hans", "zh-Hant", "en-US"]
            
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do {
                try handler.perform([request])
            } catch {
                print("Failed to perform OCR: \(error)")
                DispatchQueue.main.async { completion([]) }
            }
        }
    }
    
    private static func parseWeChatHistory(lines: [(text: String, y: CGFloat, h: CGFloat)]) -> [NewsItem] {
        var items: [NewsItem] = []
        let uiCruft: Set<String> = ["赞和收藏", "最近阅读", "•••", "只保留最近一个月的浏览记录", "最近阅递"]
        
        var filteredLines: [(text: String, y: CGFloat, h: CGFloat)] = []
        for line in lines {
            let t = line.text.trimmingCharacters(in: .whitespacesAndNewlines)
            if uiCruft.contains(t) { continue }
            
            // 1. 过滤纯数字 (如页码 "79", "85")
            if Int(t) != nil || t.range(of: "^[0-9\\s]+$", options: .regularExpression) != nil { continue }
            
            // 2. 过滤日期 (如 "9月28日" 或 "9月27日")
            if t.contains("月") && t.contains("日") { continue }
            
            // 3. 过滤星期及时间头 (如 "星期日")
            let timeHeaders = ["星期日", "星期一", "星期二", "星期三", "星期四", "星期五", "星期六", "昨天", "今天", "前天"]
            if timeHeaders.contains(t) { continue }
            
            // 4. 过滤模糊系统 UI 词汇 (如 "只保留最近7天的浏览记录", "最近浏览<")
            if t.contains("最近浏览") || t.contains("最近阅读") || t.contains("最近阅递") || t.contains("只保留最近") || t.contains("浏览记录") { continue }
            
            // 5. 过滤时间 (如 "14:20")
            if t.contains(":") && t.count <= 5 { continue } // Time filter
            
            filteredLines.append(line)
        }
        
        if filteredLines.isEmpty { return items }
        
        var blocks: [[String]] = []
        var currentBlock: [String] = [filteredLines[0].text]
        var prevY: CGFloat = filteredLines[0].y
        var prevH: CGFloat = filteredLines[0].h
        
        for i in 1..<filteredLines.count {
            let line = filteredLines[i]
            let gap = prevY - line.y
            let avgH = (prevH + line.h) / 2.0
            
            // 采用字体本身高度作为参考系进行自适应空隙计算，彻底免疫长截图比例拉伸
            // 任何超过行高 2.2 倍的空隙都被视为安全的内容块切断点
            if avgH > 0 && (gap / avgH) > 2.2 {
                blocks.append(currentBlock)
                currentBlock = [line.text]
            } else {
                currentBlock.append(line.text)
            }
            prevY = line.y
            prevH = line.h
        }
        if !currentBlock.isEmpty {
            blocks.append(currentBlock)
        }
        
        for block in blocks {
            if block.isEmpty { continue }
            if block.count == 1 {
                // Only title
                items.append(NewsItem(title: block[0], author: nil))
            } else {
                // Author is typically the last element, but we must strictly guard against multi-line titles without authors
                let lastLine = block.last!
                let isShort = lastLine.count < 22
                let hasPunctuation = lastLine.contains("，") || lastLine.contains("。") || lastLine.contains("！") || lastLine.contains("？") || lastLine.contains("：") || lastLine.contains("、") || lastLine.contains("|") || lastLine.contains("“")
                
                if isShort && !hasPunctuation {
                    // Valid Author
                    let titleLines = block.dropLast()
                    let title = titleLines.joined(separator: "")
                    items.append(NewsItem(title: title, author: lastLine))
                } else {
                    // Not an author, just multi-line title fragment
                    let title = block.joined(separator: "")
                    items.append(NewsItem(title: title, author: nil))
                }
            }
        }
        
        if items.isEmpty {
            items.append(NewsItem(title: "暂无资讯，拖拽图片到此处进行识别", author: "系统"))
        }
        
        return items
    }
}
