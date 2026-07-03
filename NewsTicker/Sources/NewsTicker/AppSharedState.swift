import SwiftUI
import Foundation
import AppKit

@MainActor
final class AppSharedState: ObservableObject {
    static let shared = AppSharedState()
    
    @Published var items: [NewsItem] = [
        NewsItem(title: "初次启动，请将包含新闻截图的图片放到此处进行播报", author: "系统")
    ]
    @Published var progress = ProgressState()
    @Published var isProcessing = false
    @Published var isScrollingPaused = false
    @Published var isHidden = false
    @Published var isOCRStopped = false
    
    @Published var speed: Double = 60.0 {
        didSet {
            UserDefaults.standard.set(speed, forKey: "NewsTickerSpeed")
        }
    }
    
    @Published var directoryPath: String = "" {
        didSet {
            UserDefaults.standard.set(directoryPath, forKey: "NewsTickerDirectoryPath")
        }
    }
    
    private init() {
        // Load speed from UserDefaults
        let savedSpeed = UserDefaults.standard.double(forKey: "NewsTickerSpeed")
        if savedSpeed > 0 {
            self.speed = savedSpeed
        } else {
            self.speed = 60.0
        }
        
        // Load path from UserDefaults or fallback
        if let savedPath = UserDefaults.standard.string(forKey: "NewsTickerDirectoryPath"),
           FileManager.default.fileExists(atPath: savedPath) {
            self.directoryPath = savedPath
        } else {
            var directoryURL = URL(fileURLWithPath: "/Users/arcade/Documents/浏览播报插件/微信记录截图")
            if !FileManager.default.fileExists(atPath: directoryURL.path) {
                let homeDir = FileManager.default.homeDirectoryForCurrentUser
                directoryURL = homeDir.appendingPathComponent("Documents/微信记录截图")
                if !FileManager.default.fileExists(atPath: directoryURL.path) {
                    try? FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true, attributes: nil)
                }
            }
            self.directoryPath = directoryURL.path
        }
    }
    
    func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.title = "选择微信记录截图文件夹"
        panel.prompt = "选择"
        
        if panel.runModal() == .OK, let url = panel.url {
            self.directoryPath = url.path
            loadDailyImages()
        }
    }
    
    func loadDailyImages() {
        let directoryURL = URL(fileURLWithPath: directoryPath)
        do {
            let fileURLs = try FileManager.default.contentsOfDirectory(at: directoryURL, includingPropertiesForKeys: nil)
            let imageURLs = fileURLs.filter { $0.pathExtension.lowercased() == "png" || $0.pathExtension.lowercased() == "jpg" }
                .sorted(by: { $0.lastPathComponent < $1.lastPathComponent })
            
            guard !imageURLs.isEmpty else {
                DispatchQueue.main.async {
                    self.items = [NewsItem(title: "微信记录截图文件夹为空，请放入图片或在控制面板中选择其他文件夹", author: "系统")]
                }
                return
            }
            
            let dayOfYear = Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 1
            let batchSize = 10
            
            let startIndex = ((dayOfYear - 1) * batchSize) % imageURLs.count
            var selectedURLs: [URL] = []
            for i in 0..<batchSize {
                let index = (startIndex + i) % imageURLs.count
                selectedURLs.append(imageURLs[index])
            }
            
            DispatchQueue.main.async {
                self.progress.totalCount = selectedURLs.count
                self.progress.processedCount = 0
                self.progress.hasLoadedAny = false
                self.isProcessing = true
                self.isOCRStopped = false
            }
            
            DispatchQueue.global(qos: .userInitiated).async {
                let group = DispatchGroup()
                let semaphore = DispatchSemaphore(value: 2)
                let ocrQueue = DispatchQueue(label: "ocr.queue", attributes: .concurrent)
                
                for url in selectedURLs {
                    group.enter()
                    ocrQueue.async {
                        semaphore.wait()
                        OCRService.recognize(imageURL: url) { newItems in
                            Task { @MainActor in
                                self.progress.processedCount += 1
                                if !newItems.isEmpty && !self.isOCRStopped {
                                    if !self.progress.hasLoadedAny {
                                        self.items = newItems
                                        self.progress.hasLoadedAny = true
                                    } else {
                                        self.items.append(contentsOf: newItems)
                                    }
                                }
                            }
                            semaphore.signal()
                            group.leave()
                        }
                    }
                }
                
                group.notify(queue: .main) {
                    Task { @MainActor in
                        self.isProcessing = false
                        if !self.progress.hasLoadedAny && !self.isOCRStopped {
                            self.items = [NewsItem(title: "未能从图片中识别出有效资讯", author: "系统")]
                        }
                    }
                }
            }
        } catch {
            print("Failed to read directory: \(error)")
            Task { @MainActor in
                self.items = [NewsItem(title: "无法读取截图文件夹，请检查系统权限或重新选择文件夹", author: "系统")]
            }
        }
    }
}
