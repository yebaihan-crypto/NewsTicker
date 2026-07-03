import AppKit
import SwiftUI

class TickerWindow: NSWindow {
    override var canBecomeKey: Bool {
        return true
    }
    override var canBecomeMain: Bool {
        return true
    }
}

@main
class AppDelegate: NSObject, NSApplicationDelegate {
    var window: TickerWindow!

    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory) // Hide from dock
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let screenRect = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 800, height: 600)
        let windowWidth: CGFloat = 800
        let windowHeight: CGFloat = 40
        let windowRect = NSRect(
            x: screenRect.midX - windowWidth / 2,
            y: screenRect.minY + 20, // Start close to bottom
            width: windowWidth,
            height: windowHeight
        )
        
        window = TickerWindow(
            contentRect: windowRect,
            styleMask: [.borderless, .resizable],
            backing: .buffered,
            defer: false
        )
        
        window.isOpaque = false
        window.backgroundColor = NSColor.clear
        window.level = .floating // Stay on top
        window.isMovableByWindowBackground = true // Allow lyrics-like drag
        window.hasShadow = true
        
        // Host SwiftUI view
        let contentView = TickerView()
        let hostingView = NSHostingView(rootView: contentView)
        
        // In macOS, passing drag drop events to SwiftUI via NSHostingView is supported,
        // but often we need to explicitly register the window for dragged types if standard views miss it.
        // SwiftUI `.onDrop` handles it internally, but just to be safe:
        window.registerForDraggedTypes([.fileURL])
        
        window.contentView = hostingView
        window.makeKeyAndOrderFront(nil)
    }
}
