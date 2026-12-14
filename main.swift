import Cocoa
import WebKit
import UniformTypeIdentifiers

final class DropWebView: WKWebView {
    var onFilesDropped: (([URL]) -> Void)?

    override init(frame: NSRect, configuration: WKWebViewConfiguration) {
        super.init(frame: frame, configuration: configuration)
        registerForDraggedTypes([.fileURL])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { .copy }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let urls = (sender.draggingPasteboard.readObjects(forClasses: [NSURL.self],
                    options: [.urlReadingFileURLsOnly: true]) as? [URL]) ?? []
        let markdownURLs = urls.filter { Self.isMarkdown($0) }
        guard !markdownURLs.isEmpty else { return false }
        onFilesDropped?(markdownURLs)
        return true
    }

    static func isMarkdown(_ url: URL) -> Bool {
        ["md", "markdown", "mdown", "mkdn", "mkd"].contains(url.pathExtension.lowercased())
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, WKNavigationDelegate {
    private var window: NSWindow!
    private var webView: DropWebView!
    private var shellHTML: String?
    private var currentURL: URL?
    private var watcher: DispatchSourceFileSystemObject?
    private var reloadWork: DispatchWorkItem?
    private var pendingRender: String?
    private var textScale: Double = 1.0

    func applicationDidFinishLaunching(_ notification: Notification) {
        textScale = UserDefaults.standard.object(forKey: "textScale") as? Double ?? 1.0
        setUpMenu()
        setUpWindow()
        loadShell(baseURL: nil)
        syncDarkMode()
        DistributedNotificationCenter.default.addObserver(
            forName: NSNotification.Name("AppleInterfaceThemeChangedNotification"),
            object: nil, queue: .main) { [weak self] _ in self?.syncDarkMode() }
        NSApp.activate(ignoringOtherApps: true)
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        if webView == nil {
            DispatchQueue.main.async { if let url = urls.first { self.openFile(url) } }
            return
        }
        if let url = urls.first { openFile(url) }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    // MARK: - Setup

    private func setUpWindow() {
        let config = WKWebViewConfiguration()
        blockRemoteContent(in: config)

        webView = DropWebView(frame: NSRect(x: 0, y: 0, width: 900, height: 700), configuration: config)
        webView.navigationDelegate = self
        webView.onFilesDropped = { [weak self] urls in
            if let url = urls.first { self?.openFile(url) }
        }

        let container = NSView(frame: webView.bounds)
        container.addSubview(webView)
        webView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            webView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            webView.topAnchor.constraint(equalTo: container.topAnchor),
            webView.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])

        window = NSWindow(contentRect: container.bounds,
                          styleMask: [.titled, .closable, .miniaturizable, .resizable],
                          backing: .buffered, defer: false)
        window.contentView = container
        window.title = "Markdown Viewer"
        window.backgroundColor = .windowBackgroundColor
        window.setFrameAutosaveName("MarkdownViewerMainWindow")
        if UserDefaults.standard.object(forKey: "NSWindow Frame MarkdownViewerMainWindow") == nil {
            window.center()
        }
        window.makeKeyAndOrderFront(nil)

        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53, NSApp.modalWindow == nil {
                self?.closeFile()
                return nil
            }
            return event
        }
    }

    // Hard offline guarantee: the embedded view may never load http(s) content,
    // even if a document references remote images.
    private func blockRemoteContent(in config: WKWebViewConfiguration) {
        let encoded = """
        [{"trigger":{"url-filter":"^https?://"},"action":{"type":"block"}}]
        """
        WKContentRuleListStore.default().compileContentRuleList(
            forIdentifier: "blockRemote", encodedContentRuleList: encoded) { list, _ in
            if let list { config.userContentController.add(list) }
        }
    }

    private func setUpMenu() {
        let main = NSMenu()

        let appRoot = NSMenuItem()
        main.addItem(appRoot)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Quit Markdown Viewer",
                        action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appRoot.submenu = appMenu

        let fileRoot = NSMenuItem()
        main.addItem(fileRoot)
        let fileMenu = NSMenu(title: "File")
        fileMenu.addItem(withTitle: "Open…",
                         action: #selector(openPanel(_:)), keyEquivalent: "o")
        fileRoot.submenu = fileMenu

        let editRoot = NSMenuItem()
        main.addItem(editRoot)
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editRoot.submenu = editMenu

        let viewRoot = NSMenuItem()
        main.addItem(viewRoot)
        let viewMenu = NSMenu(title: "View")
        viewMenu.addItem(withTitle: "Bigger Text", action: #selector(zoomIn(_:)), keyEquivalent: "+")
        viewMenu.addItem(withTitle: "Smaller Text", action: #selector(zoomOut(_:)), keyEquivalent: "-")
        viewMenu.addItem(withTitle: "Reset Text Size", action: #selector(zoomReset(_:)), keyEquivalent: "0")
        viewRoot.submenu = viewMenu

        NSApp.mainMenu = main
    }

    // MARK: - File handling

    private func loadShell(baseURL: URL?) {
        if shellHTML == nil,
           let url = Bundle.main.url(forResource: "viewer", withExtension: "html"),
           let html = try? String(contentsOf: url, encoding: .utf8) {
            shellHTML = html
        }
        guard let html = shellHTML else { return }
        _ = webView.loadHTMLString(html, baseURL: baseURL)
    }

    private func openFile(_ url: URL) {
        guard let data = try? Data(contentsOf: url) else { return }
        currentURL = url.standardizedFileURL
        window.title = currentURL?.lastPathComponent ?? "Markdown Viewer"
        startWatcher()
        pendingRender = jsonString(String(decoding: data, as: UTF8.self))
        loadShell(baseURL: currentURL?.deletingLastPathComponent())
    }

    private func closeFile() {
        guard currentURL != nil else { return }
        currentURL = nil
        pendingRender = nil
        watcher?.cancel()
        watcher = nil
        window.title = "Markdown Viewer"
        webView.evaluateJavaScript("renderFromApp(null)", completionHandler: nil)
    }

    private func jsonString(_ s: String) -> String {
        String(data: try! JSONEncoder().encode(s), encoding: .utf8)!
    }

    @objc private func openPanel(_ sender: Any?) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.directoryURL = currentURL?.deletingLastPathComponent()
        if #available(macOS 11.0, *) {
            panel.allowedContentTypes = [UTType("net.daringfireball.markdown")].compactMap { $0 }
        } else {
            panel.allowedFileTypes = ["md", "markdown", "mdown", "mkdn", "mkd"]
        }
        if panel.runModal() == .OK, let url = panel.url {
            openFile(url)
        }
    }

    @objc private func closeFileAction(_ sender: Any?) { closeFile() }

    // MARK: - Auto reload

    private func startWatcher() {
        watcher?.cancel()
        watcher = nil
        guard let url = currentURL else { return }
        let fd = open(url.path, O_EVTONLY)
        guard fd >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .extend, .delete, .rename, .link],
            queue: .main)
        source.setEventHandler { [weak self] in self?.scheduleReload() }
        source.setCancelHandler { close(fd) }
        source.resume()
        watcher = source
    }

    private func scheduleReload() {
        reloadWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.reloadFromDisk() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: work)
        reloadWork = work
    }

    private func reloadFromDisk() {
        guard let url = currentURL else { return }
        guard let data = try? Data(contentsOf: url) else {
            startWatcher()
            return
        }
        startWatcher()
        webView.evaluateJavaScript("renderFromApp(\(jsonString(String(decoding: data, as: UTF8.self))))",
                                   completionHandler: nil)
    }

    // MARK: - Text size

    @objc private func zoomIn(_ sender: Any?) { setScale(textScale + 0.1) }
    @objc private func zoomOut(_ sender: Any?) { setScale(textScale - 0.1) }
    @objc private func zoomReset(_ sender: Any?) { setScale(1.0) }

    private func setScale(_ scale: Double) {
        textScale = min(2.5, max(0.6, scale))
        UserDefaults.standard.set(textScale, forKey: "textScale")
        webView?.evaluateJavaScript("setTextScale(\(textScale))", completionHandler: nil)
    }

    // MARK: - Appearance

    private func syncDarkMode() {
        let dark = NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        webView?.evaluateJavaScript("setDarkMode(\(dark))", completionHandler: nil)
    }

    // MARK: - WKNavigationDelegate

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        syncDarkMode()
        webView.evaluateJavaScript("setTextScale(\(textScale))", completionHandler: nil)
        if let js = pendingRender {
            pendingRender = nil
            webView.evaluateJavaScript("renderFromApp(\(js))", completionHandler: nil)
        }
    }

    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if navigationAction.navigationType == .linkActivated, let url = navigationAction.request.url {
            NSWorkspace.shared.open(url)
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
