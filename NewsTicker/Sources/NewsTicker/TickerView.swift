import SwiftUI
import UniformTypeIdentifiers
import AppKit

struct TickerView: View {
    @ObservedObject private var state = AppSharedState.shared
    @State private var contentWidth: CGFloat = 1000
    @State private var isHovering = false
    
    var body: some View {
        VStack(spacing: 0) {
            // Processing Status Bar
            if state.isProcessing {
                HStack(spacing: 12) {
                    ProgressView(value: Double(state.progress.processedCount), total: Double(state.progress.totalCount))
                        .progressViewStyle(.linear)
                        .accentColor(.blue)
                        .frame(width: 180)
                    
                    Text("\(state.progress.processedCount) / \(state.progress.totalCount)")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.blue)
                    
                    Button(action: {
                        state.isOCRStopped = true
                        state.isProcessing = false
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
                        .fill(state.isScrollingPaused ? Color.gray : (state.isProcessing ? Color.orange : Color(red: 1.0, green: 0.2, blue: 0.2)))
                        .frame(width: 8, height: 8)
                    Text(state.isScrollingPaused ? "PAUSE" : (state.isProcessing ? "SYNC" : "LIVE"))
                        .font(.system(size: 14, weight: .black, design: .default))
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 16)
                .frame(maxHeight: .infinity)
                .background(state.isScrollingPaused ? Color.gray.opacity(0.8) : (state.isProcessing ? Color.orange.opacity(0.8) : Color.red.opacity(0.8)))
                .onTapGesture {
                    state.isScrollingPaused.toggle()
                }
                
                if !state.isHidden {
                    ScrollingTextComponent(
                        fullAttrText: fullAttrText,
                        isScrollingPaused: state.isScrollingPaused
                    )
                    
                    // Resize handler
                    Image(systemName: "line.3.horizontal")
                        .rotationEffect(.degrees(90))
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.3))
                        .padding(.horizontal, 4)
                } else {
                    Spacer()
                    Text("内容已隐藏，右键控制面板或指示牌恢复")
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.3))
                    Spacer()
                }
            }
        }
        .frame(minWidth: state.isHidden ? 180 : 400, maxWidth: .infinity)
        .frame(height: state.isProcessing ? 66 : 40)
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
            Button("打开控制面板") {
                if let delegate = NSApplication.shared.delegate as? AppDelegate {
                    delegate.showSettingsWindow()
                }
            }
            
            Divider()
            
            Button(state.isScrollingPaused ? "恢复滚动" : "暂停滚动") {
                state.isScrollingPaused.toggle()
            }
            Button(state.isHidden ? "显示内容" : "隐藏内容") {
                state.isHidden.toggle()
            }
            
            Divider()
            
            Button("退出播报", role: .destructive) {
                NSApplication.shared.terminate(nil)
            }
        }
        .onDrop(of: [.fileURL], isTargeted: $isHovering) { providers in
            let urlProviders = providers.filter { $0.canLoadObject(ofClass: URL.self) }
            guard !urlProviders.isEmpty else { return false }
            
            state.progress.totalCount = urlProviders.count
            state.progress.processedCount = 0
            state.progress.hasLoadedAny = false
            state.isProcessing = true
            state.isOCRStopped = false
            
            DispatchQueue.global(qos: .userInitiated).async {
                let group = DispatchGroup()
                let semaphore = DispatchSemaphore(value: 2)
                let ocrQueue = DispatchQueue(label: "ocr.queue", attributes: .concurrent)
                
                for provider in urlProviders {
                    group.enter()
                    _ = provider.loadObject(ofClass: URL.self) { url, error in
                        if let url = url {
                            ocrQueue.async {
                                semaphore.wait()
                                OCRService.recognize(imageURL: url) { newItems in
                                    Task { @MainActor in
                                        state.progress.processedCount += 1
                                        if !newItems.isEmpty && !state.isOCRStopped {
                                            if !state.progress.hasLoadedAny {
                                                state.items = newItems
                                                state.progress.hasLoadedAny = true
                                            } else {
                                                state.items.append(contentsOf: newItems)
                                            }
                                        }
                                    }
                                    semaphore.signal()
                                    group.leave()
                                }
                            }
                        } else {
                            Task { @MainActor in
                                state.progress.processedCount += 1
                            }
                            group.leave()
                        }
                    }
                }
                
                group.notify(queue: .main) {
                    Task { @MainActor in
                        state.isProcessing = false
                        if !state.progress.hasLoadedAny && !state.isOCRStopped {
                            state.items = [NewsItem(title: "未能从图片中识别出有效资讯", author: "识别失败")]
                        }
                    }
                }
            }
            return true
        }
        .onAppear {
            state.loadDailyImages()
        }
    }
    
    var fullAttrText: AttributedString {
        var sep = AttributedString("   ///   ")
        sep.foregroundColor = .white.opacity(0.4)
        sep.font = .system(size: 16, weight: .black)
        
        var result = AttributedString()
        for (i, item) in state.items.enumerated() {
             result.append(item.displayAttr)
             if i < state.items.count - 1 {
                 result.append(sep)
             }
        }
        return result
    }
}

@MainActor
class ScrollState: ObservableObject {
    @Published var offset: CGFloat = 0
    var lastUpdateDate: Date = Date()
    var speed: Double {
        AppSharedState.shared.speed
    }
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
