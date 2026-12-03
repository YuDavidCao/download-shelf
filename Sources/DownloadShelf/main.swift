import AppKit
import ServiceManagement
import SwiftUI

let screenMargin: CGFloat = 12
let frameName = "DownloadShelf"  // UserDefaults key AppKit saves the panel's position under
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
    @Published var error: String?  // replaces the list
    @Published var notice: String?  // shown above the list
    @Published var collapsed = UserDefaults.standard.bool(forKey: "collapsed") {
        didSet { UserDefaults.standard.set(collapsed, forKey: "collapsed") }
    }
    let dir = ProcessInfo.processInfo.environment["DOWNLOADSHELF_DIR"].map { URL(fileURLWithPath: $0) }
        ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads")
    private var watcher: DispatchSourceFileSystemObject?

    /// Read from the system each time, so it stays right if the user changes it in System Settings.
    var startsAtLogin: Bool {
        // Awaiting approval counts as on, so the next click unregisters instead of registering again.
        get { [.enabled, .requiresApproval].contains(SMAppService.mainApp.status) }
        set {
            objectWillChange.send()
            do {
                if newValue { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                notice = SMAppService.mainApp.status == .requiresApproval
                    ? "Approve DownloadShelf in System Settings › General › Login Items." : nil
            } catch {
                notice = "Couldn't change Start at Login: \(error.localizedDescription)"
            }
        }
    }

    func start() {
        reload()
        let fd = open(dir.path, O_EVTONLY)
        guard fd >= 0 else { notice = "Can't watch Downloads, so the list won't update by itself."; return }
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
    @State private var query = ""
    @State private var selection = Set<URL>()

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
                    Menu {
                        Toggle("Start at Login", isOn: $shelf.startsAtLogin)
                        Divider()
                        Button("Quit DownloadShelf") { NSApp.terminate(nil) }
                    } label: { Image(systemName: "ellipsis.circle") }
                        .menuStyle(.button)
                        .menuIndicator(.hidden)
                        .fixedSize()
                        .help("More")
                }
                .buttonStyle(.plain)
                .padding(10)
                .contentShape(Rectangle())
                .gesture(WindowDragGesture())
                TextField("Search", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .padding([.horizontal, .bottom], 10)
                if let notice = shelf.notice {
                    Text(notice).font(.caption).foregroundStyle(.secondary).padding([.horizontal, .bottom], 10)
                }
                Divider()
                if let error = shelf.error {
                    Text(error).font(.callout).foregroundStyle(.red).padding()
                    Spacer()
                } else {
                    let visible = query.isEmpty ? shelf.files
                        : shelf.files.filter { $0.lastPathComponent.localizedCaseInsensitiveContains(query) }
                    // Dragging a selected row drags every selected row (⌘/⇧-click to select several).
                    List(visible, id: \.self, selection: $selection) { url in
                        HStack {
                            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                                .resizable().frame(width: 20, height: 20)
                            Text(url.lastPathComponent).lineLimit(1).truncationMode(.middle)
                        }
                        .help(url.lastPathComponent)
                        .draggable(containerItemID: url)
                    }
                    .dragContainer(for: URL.self, itemID: \.self) { ids in ids }
                    .dragContainerSelection(visible.filter(selection.contains))  // never drag hidden or deleted files
                    .scrollContentBackground(.hidden)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        }
    }
}

/// Borderless panels can't take keyboard focus by default; the search field needs it.
final class ShelfPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
    let shelf = Shelf()
    var panel: NSPanel!

    func applicationDidFinishLaunching(_ notification: Notification) {
        panel = ShelfPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.becomesKeyOnlyIfNeeded = true  // only the search field takes keystrokes away from the app you're in
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        let host = NSHostingView(rootView: ShelfView(shelf: shelf) { [weak self] in
            self?.shelf.collapsed.toggle()
            self?.resize()
        }.allowsWindowActivationEvents(true))  // the panel is rarely key, so most clicks count as "activating" ones
        host.sizingOptions = []  // the panel's frame comes from resize(), not from SwiftUI
        panel.contentView = host
        shelf.start()
        // Restore last launch's frame (force: the panel isn't resizable, so without it only the origin comes back).
        // First launch: a zero-size frame at the bottom-right corner of the main display; resize() grows it from there.
        if !panel.setFrameUsingName(frameName, force: true), let area = NSScreen.screens.first?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x: area.maxX - screenMargin, y: area.minY + screenMargin))
        }
        panel.setFrameAutosaveName(frameName)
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
