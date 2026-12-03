import AppKit
import SwiftUI

let screenMargin: CGFloat = 12
let expandedSize = NSSize(width: 300, height: 420)
let collapsedSize = NSSize(width: 48, height: 48)

/// Visible files in `dir`, most recently added first (Finder's "Date Added").
func listFiles(in dir: URL) throws -> [URL] {
    let key = URLResourceKey.addedToDirectoryDateKey
    let urls = try FileManager.default.contentsOfDirectory(
        at: dir, includingPropertiesForKeys: [key], options: .skipsHiddenFiles)
    return urls
        .map { ($0, (try? $0.resourceValues(forKeys: [key]).addedToDirectoryDate) ?? .distantPast) }
        .sorted { $0.1 > $1.1 }
        .map(\.0)
}

@MainActor final class Shelf: ObservableObject {
    @Published var files: [URL] = []
    @Published var error: String?
    @Published var collapsed = false
    let dir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads")
    private var watcher: DispatchSourceFileSystemObject?

    func start() {
        reload()
        let fd = open(dir.path, O_EVTONLY)
        guard fd >= 0 else { error = error ?? "Can't watch \(dir.path) for changes."; return }  // keep reload()'s more useful message
        // A .write on a directory fires when entries are added, removed or renamed.
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: .write, queue: .main)
        source.setEventHandler { [weak self] in MainActor.assumeIsolated { self?.reload() } }
        source.setCancelHandler { close(fd) }
        source.resume()
        watcher = source
    }

    func reload() {
        do {
            files = try listFiles(in: dir)
            error = nil
        } catch {
            self.error = "Can't read Downloads. Allow it in System Settings › Privacy & Security › Files & Folders, then quit and reopen DownloadShelf.\n\n\(error.localizedDescription)"
        }
    }
}

struct ShelfView: View {
    @ObservedObject var shelf: Shelf
    let toggle: () -> Void

    var body: some View {
        if shelf.collapsed {
            // Not a Button: a Button swallows the mouse-down, so the widget couldn't be dragged.
            Image(systemName: "arrow.down.circle.fill")
                .font(.system(size: 26))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.regularMaterial, in: Circle())
                .contentShape(Circle())
                .onTapGesture(perform: toggle)
                .gesture(WindowDragGesture())
                .help("Show Downloads (drag to move)")
                .accessibilityLabel("Show Downloads")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction(.default, toggle)
        } else {
            VStack(spacing: 0) {
                HStack {
                    Text("Downloads").font(.headline)
                    Spacer()
                    Button(action: toggle) { Image(systemName: "minus.circle") }.help("Hide")
                    Button { NSApp.terminate(nil) } label: { Image(systemName: "xmark.circle") }.help("Quit")
                }
                .buttonStyle(.plain)
                .padding(10)
                .contentShape(Rectangle())
                .gesture(WindowDragGesture())
                Divider()
                if let error = shelf.error {
                    Text(error).font(.callout).foregroundStyle(.red).padding()
                    Spacer()
                } else {
                    List(shelf.files, id: \.self) { url in
                        HStack {
                            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                                .resizable().frame(width: 20, height: 20)
                            Text(url.lastPathComponent).lineLimit(1).truncationMode(.middle)
                        }
                        .help(url.lastPathComponent)
                        .onDrag { NSItemProvider(object: url as NSURL) }
                    }
                    .scrollContentBackground(.hidden)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        }
    }
}

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
    let shelf = Shelf()
    var panel: NSPanel!

    func applicationDidFinishLaunching(_ notification: Notification) {
        panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        let host = NSHostingView(rootView: ShelfView(shelf: shelf) { [weak self] in
            self?.shelf.collapsed.toggle()
            self?.resize()
        }.allowsWindowActivationEvents(true))  // the panel never becomes key, so every click is an "activating" one
        host.sizingOptions = []  // the panel's frame comes from resize(), not from SwiftUI
        panel.contentView = host
        shelf.start()
        // Start as a zero-size frame at the bottom-right corner of the main display; resize() grows it from there.
        if let area = NSScreen.screens.first?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x: area.maxX - screenMargin, y: area.minY + screenMargin))
        }
        resize()
        panel.orderFrontRegardless()
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in MainActor.assumeIsolated { self?.resize() } }
    }

    /// Sizes the panel for the current state, keeping the corner nearest the screen's corner fixed
    /// (so it grows away from the edge it was dragged to) and the whole panel on screen.
    func resize() {
        guard let area = (panel.screen ?? NSScreen.screens.first)?.visibleFrame else { return }
        let size = shelf.collapsed ? collapsedSize : expandedSize
        let old = panel.frame
        let x = old.midX > area.midX ? old.maxX - size.width : old.minX
        let y = old.midY > area.midY ? old.maxY - size.height : old.minY
        panel.setFrame(NSRect(x: min(max(x, area.minX), area.maxX - size.width),
                              y: min(max(y, area.minY), area.maxY - size.height),
                              width: size.width, height: size.height), display: true)
        panel.invalidateShadow()
    }
}

func selfTest() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    for name in ["old.txt", ".hidden", "new.txt"] {
        FileManager.default.createFile(atPath: dir.appendingPathComponent(name).path, contents: nil)
        sleep(1)  // Date Added has whole-second precision
    }
    let names = try listFiles(in: dir).map(\.lastPathComponent)
    precondition(names == ["new.txt", "old.txt"], "listFiles gave \(names)")
    print("self-test ok")
}

if CommandLine.arguments.contains("--self-test") {
    try selfTest()
    exit(0)
}
MainActor.assumeIsolated {
    let delegate = AppDelegate()
    NSApplication.shared.delegate = delegate
    NSApplication.shared.run()
}
