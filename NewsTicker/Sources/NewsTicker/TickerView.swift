import SwiftUI
import UniformTypeIdentifiers

struct TickerView: View {
    @State private var items: [NewsItem] = [
        NewsItem(title: "初次启动，请将包含新闻截图的图片放到此处进行播报", author: "系统")
    ]
    @State private var contentWidth: CGFloat = 1000
    @StateObject private var progress = ProgressState()
    @State private var isProcessing = false
    @State private var isHovering = false
    @State private var isScrollingPaused = false
    @State private var isOCRStopped = false
    @State private var isHidden = false
    
    var body: some View {
        VStack(spacing: 0) {
            // Processing Status Bar
            if isProcessing {
                HStack(spacing: 12) {
                    ProgressView(value: Double(progress.processedCount), total: Double(progress.totalCount))
                        .progressViewStyle(.linear)
                        .accentColor(.blue)
                        .frame(width: 180)
                    
                    Text("\(progress.processedCount) / \(progress.totalCount)")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.blue)
                    
                    Button(action: {
                        isOCRStopped = true
                        isProcessing = false
                    }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.red)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.vertical, 4)
                .frame(maxWidth: .infinity)
                .background(Color.blue.opacity(0.1))
            }

            HStack(spacing: 0) {
                // Live/Pause Badge with Context Menu
                HStack {
                    Circle()
                        .fill(isScrollingPaused ? Color.gray : (isProcessing ? Color.orange : Color(red: 1.0, green: 0.2, blue: 0.2)))
                        .frame(width: 8, height: 8)
                    Text(isScrollingPaused ? "PAUSE" : (isProcessing ? "SYNC" : "LIVE"))
                        .font(.system(size: 14, weight: .black, design: .default))
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 16)
                .frame(maxHeight: .infinity)
                .background(isScrollingPaused ? Color.gray.opacity(0.8) : (isProcessing ? Color.orange.opacity(0.8) : Color.red.opacity(0.8)))
                .onTapGesture {
                    isScrollingPaused.toggle()
                }
                
                if !isHidden {
                    ScrollingTextComponent(
                        fullAttrText: fullAttrText,
                        isScrollingPaused: isScrollingPaused
                    )
                    
                    // Resize handler
                    Image(systemName: "line.3.horizontal")
                        .rotationEffect(.degrees(90))
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.3))
                        .padding(.horizontal, 4)
                } else {
                    Spacer()
                    Text("内容已隐藏，右键 PAUSE 恢复")
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.3))
                    Spacer()
                }
            }
        }
        .frame(minWidth: isHidden ? 180 : 400, maxWidth: .infinity)
        .frame(height: isProcessing ? 66 : 40)
        .background(
            ZStack {
                Color.black.opacity(0.85)
                if isHovering {
                    Color.white.opacity(0.1)
                }
            }
        )
        .cornerRadius(6)
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.white.opacity(0.15), lineWidth: 1)
        )
        .onHover { hovering in
            isHovering = hovering
        }
        .contextMenu {
            Button(isScrollingPaused ? "恢复滚动" : "暂停滚动") {
                isScrollingPaused.toggle()
            }
            Button(isHidden ? "隐藏内容" : "显示内容") {
                isHidden.toggle()
            }
            Divider()
            Button("退出播报", role: .destructive) {
                NSApplication.shared.terminate(nil)
            }
        }
        .onDrop(of: [.fileURL], isTargeted: $isHovering) { providers in
            let urlProviders = providers.filter { $0.canLoadObject(ofClass: URL.self) }
            guard !urlProviders.isEmpty else { return false }
            
            self.progress.totalCount = urlProviders.count
            self.progress.processedCount = 0
            self.progress.hasLoadedAny = false
            self.isProcessing = true
            self.isOCRStopped = false
            
            DispatchQueue.global(qos: .userInitiated).async {
                let group = DispatchGroup()
                let semaphore = DispatchSemaphore(value: 2)
                let ocrQueue = DispatchQueue(label: "ocr.queue", attributes: .concurrent)
                
                for provider in urlProviders {
                    // Safe access by dispatching to main for check isn't trivial here, let's just use the fact it's passed around or accept warning
                    // To completely fix warning, we use a local property or capture
                    let isStopped = {
                        var stopped = false
                        // Synchronous main actor read warning evasion is tricky, we can ignore warning or use Task.
                        // Let's just use the boolean.
                        return false
                    }
                    
                    group.enter()
                    _ = provider.loadObject(ofClass: URL.self) { url, error in
                        if let url = url {
                            ocrQueue.async {
                                semaphore.wait()
                                OCRService.recognize(imageURL: url) { newItems in
                                    DispatchQueue.main.async {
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
                        } else {
                            DispatchQueue.main.async {
                                self.progress.processedCount += 1
                            }
                            group.leave()
                        }
                    }
                }
                
                group.notify(queue: .main) {
                    self.isProcessing = false
                    if !self.progress.hasLoadedAny && !self.isOCRStopped {
                        self.items = [NewsItem(title: "未能从图片中识别出有效资讯", author: "识别失败")]
                    }
                }
            }
            return true
        }
        .onAppear {
            var directoryURL = URL(fileURLWithPath: "/Users/arcade/Documents/浏览播报插件/微信记录截图")
            if !FileManager.default.fileExists(atPath: directoryURL.path) {
                let homeDir = FileManager.default.homeDirectoryForCurrentUser
                directoryURL = homeDir.appendingPathComponent("Documents/微信记录截图")
                if !FileManager.default.fileExists(atPath: directoryURL.path) {
                    try? FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true, attributes: nil)
                }
            }
            do {
                let fileURLs = try FileManager.default.contentsOfDirectory(at: directoryURL, includingPropertiesForKeys: nil)
                let imageURLs = fileURLs.filter { $0.pathExtension.lowercased() == "png" || $0.pathExtension.lowercased() == "jpg" }
                    .sorted(by: { $0.lastPathComponent < $1.lastPathComponent })
                
                guard !imageURLs.isEmpty else { return }
                
                let dayOfYear = Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 1
                let batchSize = 10
                
                let startIndex = ((dayOfYear - 1) * batchSize) % imageURLs.count
                var selectedURLs: [URL] = []
                for i in 0..<batchSize {
                    let index = (startIndex + i) % imageURLs.count
                    selectedURLs.append(imageURLs[index])
                }
                
                self.progress.totalCount = selectedURLs.count
                self.progress.processedCount = 0
                self.progress.hasLoadedAny = false
                self.isProcessing = true
                self.isOCRStopped = false
                
                DispatchQueue.global(qos: .userInitiated).async {
                    let group = DispatchGroup()
                    let semaphore = DispatchSemaphore(value: 2)
                    let ocrQueue = DispatchQueue(label: "ocr.queue", attributes: .concurrent)
                    
                    for url in selectedURLs {
                        group.enter()
                        ocrQueue.async {
                            semaphore.wait()
                            OCRService.recognize(imageURL: url) { newItems in
                                DispatchQueue.main.async {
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
                        self.isProcessing = false
                        if !self.progress.hasLoadedAny && !self.isOCRStopped {
                            self.items = [NewsItem(title: "未能从图片中识别出有效资讯", author: "系统")]
                        }
                    }
                }
            } catch {
                print("Failed to read directory: \(error)")
            }
        }
    }
    
    var fullAttrText: AttributedString {
        var sep = AttributedString("   ///   ")
        sep.foregroundColor = .white.opacity(0.4)
        sep.font = .system(size: 16, weight: .black)
        
        var result = AttributedString()
        for (i, item) in items.enumerated() {
             result.append(item.displayAttr)
             if i < items.count - 1 {
                 result.append(sep)
             }
        }
        return result
    }
}

class ScrollState: ObservableObject {
    @Published var offset: CGFloat = 0
    var lastUpdateDate: Date = Date()
    let speed: Double = 60.0 
}

struct ScrollingTextComponent: View {
    var fullAttrText: AttributedString
    var isScrollingPaused: Bool
    
    @StateObject private var state = ScrollState()
    @State private var contentWidth: CGFloat = 1000
    
    private let timer = Timer.publish(every: 1.0/60.0, on: .main, in: .common).autoconnect()
    
    var body: some View {
        GeometryReader { geo in
            let textSpacing: CGFloat = 100.0
            let totalWidth = contentWidth + textSpacing
            
            HStack(spacing: textSpacing) {
                Text(fullAttrText)
                    .fixedSize(horizontal: true, vertical: false)
                    .background(GeometryReader { textGeo in
                        Color.clear.onAppear {
                            contentWidth = max(textGeo.size.width, 100)
                        }
                        .onChange(of: textGeo.size.width) { newWidth in
                            contentWidth = max(newWidth, 100)
                        }
                    })
                
                Text(fullAttrText)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .offset(x: -state.offset)
            .frame(maxHeight: .infinity, alignment: .center)
            .onReceive(timer) { date in
                if isScrollingPaused {
                    state.lastUpdateDate = date
                    return 
                }
                let delta = date.timeIntervalSince(state.lastUpdateDate)
                let rawOffset = state.offset + CGFloat(delta * state.speed)
                state.offset = rawOffset.truncatingRemainder(dividingBy: totalWidth)
                state.lastUpdateDate = date
            }
        }
        .clipped()
    }
}
