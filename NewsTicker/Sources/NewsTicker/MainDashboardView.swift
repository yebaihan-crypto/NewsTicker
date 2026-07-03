import SwiftUI
import AppKit

struct MainDashboardView: View {
    @ObservedObject private var state = AppSharedState.shared
    
    // 编辑相关状态
    @State private var editingId: UUID? = nil
    @State private var editingTitle: String = ""
    @State private var editingAuthor: String = ""
    
    var body: some View {
        VStack(spacing: 0) {
            // 头部标题栏 (Header)
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("NewsTicker")
                        .font(.system(size: 24, weight: .black))
                        .foregroundColor(Color(red: 1.0, green: 0.2, blue: 0.2)) // 鲜艳红
                    Text("桌面悬浮资讯播报控制面板")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.gray)
                }
                Spacer()
                
                // 运行状态徽章
                HStack(spacing: 6) {
                    Circle()
                        .fill(state.isScrollingPaused ? Color.gray : (state.isProcessing ? Color.orange : Color(red: 1.0, green: 0.2, blue: 0.2)))
                        .frame(width: 8, height: 8)
                    Text(state.isScrollingPaused ? "已暂停" : (state.isProcessing ? "同步中" : "播报中"))
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.white)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Color(white: 0.15))
                .cornerRadius(12)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .background(Color(white: 0.08))
            
            Divider()
                .background(Color(white: 0.15))
            
            ScrollView {
                VStack(spacing: 20) {
                    
                    // 区域 1: 路径设置
                    VStack(alignment: .leading, spacing: 8) {
                        Text("当前截图扫描文件夹")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.gray)
                        
                        HStack(spacing: 10) {
                            Text(state.directoryPath)
                                .font(.system(size: 12, design: .monospaced))
                                .foregroundColor(.white)
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color(white: 0.05))
                                .cornerRadius(6)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6)
                                        .stroke(Color(white: 0.15), lineWidth: 1)
                                )
                            
                            Button(action: {
                                state.chooseFolder()
                            }) {
                                Image(systemName: "folder.badge.gearshape")
                                    .font(.system(size: 14))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(Color(red: 1.0, green: 0.2, blue: 0.2))
                                    .cornerRadius(6)
                            }
                            .buttonStyle(.plain)
                            .help("更换截图文件夹")
                        }
                    }
                    .padding(.horizontal, 20)
                    
                    // 区域 2: 播放与速度控制
                    VStack(alignment: .leading, spacing: 12) {
                        Text("播报控制")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.gray)
                        
                        VStack(spacing: 14) {
                            // 暂停按钮与重扫按钮
                            HStack(spacing: 12) {
                                Button(action: {
                                    state.isScrollingPaused.toggle()
                                }) {
                                    HStack {
                                        Image(systemName: state.isScrollingPaused ? "play.fill" : "pause.fill")
                                        Text(state.isScrollingPaused ? "恢复播报" : "暂停播报")
                                    }
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(state.isScrollingPaused ? Color(red: 1.0, green: 0.2, blue: 0.2) : Color(white: 0.15))
                                    .cornerRadius(6)
                                }
                                .buttonStyle(.plain)
                                
                                Button(action: {
                                    state.loadDailyImages()
                                }) {
                                    HStack {
                                        Image(systemName: "arrow.clockwise")
                                        Text("重新扫描")
                                    }
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(Color(white: 0.15))
                                    .cornerRadius(6)
                                }
                                .buttonStyle(.plain)
                            }
                            
                            // 速度滑块
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text("滚动速度")
                                        .font(.system(size: 12))
                                        .foregroundColor(Color(white: 0.7))
                                    Spacer()
                                    Text("\(Int(state.speed)) px/s")
                                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                                        .foregroundColor(Color(red: 1.0, green: 0.2, blue: 0.2))
                                }
                                
                                Slider(value: $state.speed, in: 20...200, step: 5)
                                    .accentColor(Color(red: 1.0, green: 0.2, blue: 0.2))
                            }
                        }
                        .padding(16)
                        .background(Color(white: 0.08))
                        .cornerRadius(8)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(Color(white: 0.15), lineWidth: 1)
                        )
                    }
                    .padding(.horizontal, 20)
                    
                    // OCR 进度条 (仅在 OCR 运行中显示)
                    if state.isProcessing {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("正在识别今天的截图...")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(.orange)
                                Spacer()
                                Text("\(state.progress.processedCount) / \(state.progress.totalCount)")
                                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                                    .foregroundColor(.orange)
                            }
                            
                            ProgressView(value: Double(state.progress.processedCount), total: Double(state.progress.totalCount))
                                .progressViewStyle(.linear)
                                .accentColor(.orange)
                        }
                        .padding(14)
                        .background(Color.orange.opacity(0.08))
                        .cornerRadius(8)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(Color.orange.opacity(0.2), lineWidth: 1)
                        )
                        .padding(.horizontal, 20)
                    }
                    
                    // 区域 3: 实时资讯列表
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("今日播报内容 (\(state.items.count) 条)")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.gray)
                            Spacer()
                        }
                        
                        VStack(spacing: 8) {
                            if state.items.isEmpty {
                                Text("今日无播报内容")
                                    .font(.system(size: 12))
                                    .foregroundColor(Color(white: 0.4))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 30)
                            } else {
                                ForEach(state.items) { item in
                                    if let idx = state.items.firstIndex(where: { $0.id == item.id }) {
                                        HStack(alignment: .center, spacing: 8) {
                                            // 序号
                                            Text("\(idx + 1).")
                                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                                .foregroundColor(Color(red: 1.0, green: 0.2, blue: 0.2))
                                                .frame(width: 25, alignment: .leading)
                                            
                                            if editingId == item.id {
                                                // 行内编辑视图
                                                VStack(alignment: .leading, spacing: 6) {
                                                    TextField("修改标题内容", text: $editingTitle)
                                                        .textFieldStyle(.plain)
                                                        .font(.system(size: 12))
                                                        .padding(6)
                                                        .background(Color(white: 0.12))
                                                        .foregroundColor(.white)
                                                        .cornerRadius(4)
                                                        .overlay(
                                                            RoundedRectangle(cornerRadius: 4)
                                                                .stroke(Color(red: 1.0, green: 0.2, blue: 0.2), lineWidth: 1)
                                                        )
                                                    
                                                    TextField("修改作者/来源 (选填)", text: $editingAuthor)
                                                        .textFieldStyle(.plain)
                                                        .font(.system(size: 11))
                                                        .padding(6)
                                                        .background(Color(white: 0.12))
                                                        .foregroundColor(.white)
                                                        .cornerRadius(4)
                                                        .overlay(
                                                            RoundedRectangle(cornerRadius: 4)
                                                                .stroke(Color(white: 0.2), lineWidth: 1)
                                                        )
                                                    
                                                    HStack(spacing: 8) {
                                                        Button(action: {
                                                            state.items[idx] = NewsItem(title: editingTitle, author: editingAuthor.isEmpty ? nil : editingAuthor)
                                                            editingId = nil
                                                        }) {
                                                            Text("保存")
                                                                .font(.system(size: 10, weight: .bold))
                                                                .foregroundColor(.white)
                                                                .padding(.horizontal, 10)
                                                                .padding(.vertical, 4)
                                                                .background(Color(red: 1.0, green: 0.2, blue: 0.2))
                                                                .cornerRadius(4)
                                                        }
                                                        .buttonStyle(.plain)
                                                        
                                                        Button(action: {
                                                            editingId = nil
                                                        }) {
                                                            Text("取消")
                                                                .font(.system(size: 10, weight: .bold))
                                                                .foregroundColor(.gray)
                                                                .padding(.horizontal, 10)
                                                                .padding(.vertical, 4)
                                                                .background(Color(white: 0.15))
                                                                .cornerRadius(4)
                                                        }
                                                        .buttonStyle(.plain)
                                                    }
                                                    .padding(.top, 2)
                                                }
                                            } else {
                                                // 普通展示视图
                                                VStack(alignment: .leading, spacing: 4) {
                                                    Text(item.title)
                                                        .font(.system(size: 12, weight: .bold))
                                                        .foregroundColor(.white)
                                                        .lineLimit(3)
                                                        .multilineTextAlignment(.leading)
                                                        .fixedSize(horizontal: false, vertical: true)
                                                    
                                                    if let author = item.author, !author.isEmpty {
                                                        Text("── \(author)")
                                                            .font(.system(size: 10))
                                                            .foregroundColor(.gray)
                                                    }
                                                }
                                                
                                                Spacer()
                                                
                                                // 编辑与删除按钮 (垃圾桶和铅笔)
                                                HStack(spacing: 6) {
                                                    Button(action: {
                                                        editingId = item.id
                                                        editingTitle = item.title
                                                        editingAuthor = item.author ?? ""
                                                    }) {
                                                        Image(systemName: "pencil")
                                                            .font(.system(size: 11))
                                                            .foregroundColor(.gray)
                                                            .padding(6)
                                                            .background(Color(white: 0.12))
                                                            .cornerRadius(4)
                                                    }
                                                    .buttonStyle(.plain)
                                                    .help("编辑此条内容")
                                                    
                                                    Button(action: {
                                                        state.items.remove(at: idx)
                                                    }) {
                                                        Image(systemName: "trash")
                                                            .font(.system(size: 11))
                                                            .foregroundColor(.red)
                                                            .padding(6)
                                                            .background(Color.red.opacity(0.1))
                                                            .cornerRadius(4)
                                                    }
                                                    .buttonStyle(.plain)
                                                    .help("删除此条内容")
                                                }
                                            }
                                        }
                                        .padding(10)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .background(Color(white: 0.08))
                                        .cornerRadius(6)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 6)
                                                .stroke(Color(white: 0.15), lineWidth: 0.5)
                                        )
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    
                }
                .padding(.vertical, 20)
            }
            
            Divider()
                .background(Color(white: 0.15))
            
            // 底部辅助动作栏
            HStack(spacing: 12) {
                Button(action: {
                    let url = URL(fileURLWithPath: state.directoryPath)
                    NSWorkspace.shared.open(url)
                }) {
                    HStack {
                        Image(systemName: "macwindow.on.rectangle")
                        Text("在 Finder 中打开文件夹")
                    }
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(Color(white: 0.8))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color(white: 0.12))
                    .cornerRadius(6)
                }
                .buttonStyle(.plain)
                
                Spacer()
                
                Button(action: {
                    NSApplication.shared.terminate(nil)
                }) {
                    Text("退出软件")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.red)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.red.opacity(0.1))
                        .cornerRadius(6)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
            .background(Color(white: 0.05))
        }
        .frame(minWidth: 550, minHeight: 600)
        .background(Color(white: 0.05)) // 极致深灰/黑背景
        .preferredColorScheme(.dark)
    }
}
