import Cocoa
import WebKit
import UniformTypeIdentifiers

final class DropWebView: WKWebView {
    var onFilesDropped: (([URL]) -> Void)?

    override init(frame: NSRect, configuration: WKWebViewConfiguration) {
        super.init(frame: frame, configuration: configuration)
        registerForDraggedTypes([.fileURL])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        .copy
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let urls = (sender.draggingPasteboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        ) as? [URL]) ?? []

        let markdownURLs = urls.filter { Self.isMarkdown($0) }
        guard !markdownURLs.isEmpty else { return false }
        onFilesDropped?(markdownURLs)
        return true
    }

    static func isMarkdown(_ url: URL) -> Bool {
        ["md", "markdown", "mdown", "mkdn", "mkd"]
            .contains(url.pathExtension.lowercased())
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, WKNavigationDelegate {
    private var window: NSWindow!
    private var webView: DropWebView?
    private var shellHTML: String?
    private var currentURL: URL?
    private var watcher: DispatchSourceFileSystemObject?
    private var reloadWork: DispatchWorkItem?
    private var pendingRender: String?
    private var pendingOpenURL: URL?
    private var textScale: Double = 1.0

    func applicationDidFinishLaunching(_ notification: Notification) {
        textScale = UserDefaults.standard.object(forKey: "textScale") as? Double ?? 1.0
        setUpMenu()
        setUpWindow()
        observeAppearanceChanges()
        createWebViewWithOfflineRules()
        NSApp.activate(ignoringOtherApps: true)
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        guard let url = urls.first(where: { DropWebView.isMarkdown($0) }) else { return }

        guard webView != nil else {
            pendingOpenURL = url
            return
        }
        openFile(url)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    // MARK: - Setup

    private func setUpWindow() {
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 900, height: 700),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Markdown Viewer"
        window.backgroundColor = .windowBackgroundColor
        window.setFrameAutosaveName("MarkdownViewerMainWindow")

        if UserDefaults.standard.object(forKey: "NSWindow Frame MarkdownViewerMainWindow") == nil {
            window.center()
        }
        window.contentView = NSView(frame: window.contentRect(forFrameRect: window.frame))
        window.makeKeyAndOrderFront(nil)

        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53, NSApp.modalWindow == nil {
                self?.closeFile()
                return nil
            }
            return event
        }
    }

    private func observeAppearanceChanges() {
        DistributedNotificationCenter.default.addObserver(
            forName: NSNotification.Name("AppleInterfaceThemeChangedNotification"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.syncDarkMode()
        }
    }

    // Compile and install the rule list BEFORE creating/loading the web view.
    // This avoids a startup race where the first document could request remote
    // images before the offline content blocker was attached.
    private func createWebViewWithOfflineRules() {
        let config = WKWebViewConfiguration()
        let rules = """
        [{"trigger":{"url-filter":"^https?://"},"action":{"type":"block"}}]
        """

        WKContentRuleListStore.default().compileContentRuleList(
            forIdentifier: "MarkdownViewerBlockRemote",
            encodedContentRuleList: rules
        ) { [weak self] list, error in
            DispatchQueue.main.async {
                guard let self else { return }

                guard let list else {
                    let detail = error?.localizedDescription ?? "Unknown WebKit error."
                    self.showError(
                        "Markdown Viewer couldn't initialise its offline renderer.\n\n" + detail
                    )
                    return
                }

                config.userContentController.add(list)
                self.installWebView(using: config)
            }
        }
    }

    private func installWebView(using config: WKWebViewConfiguration) {
        let view = DropWebView(
            frame: NSRect(x: 0, y: 0, width: 900, height: 700),
            configuration: config
        )
        view.navigationDelegate = self
        view.onFilesDropped = { [weak self] urls in
            guard let url = urls.first else { return }
            self?.openFile(url)
        }

        let container = NSView(frame: window.contentView?.bounds ?? .zero)
        container.addSubview(view)
        view.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            view.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            view.topAnchor.constraint(equalTo: container.topAnchor),
            view.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])

        webView = view
        window.contentView = container

        if let url = pendingOpenURL {
            pendingOpenURL = nil
            openFile(url)
        } else {
            loadShell(baseURL: nil)
        }
        syncDarkMode()
    }

    private func setUpMenu() {
        let main = NSMenu()

        let appRoot = NSMenuItem()
        main.addItem(appRoot)
        let appMenu = NSMenu()
        appMenu.addItem(
            withTitle: "Quit Markdown Viewer",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        appRoot.submenu = appMenu

        let fileRoot = NSMenuItem()
        main.addItem(fileRoot)
        let fileMenu = NSMenu(title: "File")
        fileMenu.addItem(
            withTitle: "Open…",
            action: #selector(openPanel(_:)),
            keyEquivalent: "o"
        )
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

        guard let html = shellHTML else {
            showError("The built-in Markdown renderer is missing from the app.")
            return
        }
        webView?.loadHTMLString(html, baseURL: baseURL)
    }

    private func openFile(_ url: URL) {
        guard DropWebView.isMarkdown(url) else {
            showError("Please choose a Markdown file (.md).")
            return
        }

        do {
            let data = try Data(contentsOf: url)
            currentURL = url.standardizedFileURL
            window.title = currentURL?.lastPathComponent ?? "Markdown Viewer"
            startWatcher()
            pendingRender = jsonString(String(decoding: data, as: UTF8.self))
            loadShell(baseURL: currentURL?.deletingLastPathComponent())
        } catch {
            showError("Couldn't open the selected file.\n\n" + error.localizedDescription)
        }
    }

    private func closeFile() {
        guard currentURL != nil else { return }
        currentURL = nil
        pendingRender = nil
        reloadWork?.cancel()
        reloadWork = nil
        watcher?.cancel()
        watcher = nil
        window.title = "Markdown Viewer"
        webView?.evaluateJavaScript("renderFromApp(null)", completionHandler: nil)
    }

    private func jsonString(_ string: String) -> String {
        let data = (try? JSONEncoder().encode(string)) ?? Data("\"\"".utf8)
        return String(decoding: data, as: UTF8.self)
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

    private func showError(_ message: String) {
        let alert = NSAlert()
        alert.messageText = "Markdown Viewer"
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    // MARK: - Auto reload

    private func startWatcher() {
        watcher?.cancel()
        watcher = nil

        guard let url = currentURL else { return }
        let descriptor = open(url.path, O_EVTONLY)
        guard descriptor >= 0 else { return }

        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descriptor,
            eventMask: [.write, .extend, .delete, .rename, .link],
            queue: .main
        )
        source.setEventHandler { [weak self] in
            self?.scheduleReload()
        }
        source.setCancelHandler {
            close(descriptor)
        }
        source.resume()
        watcher = source
    }

    private func scheduleReload() {
        reloadWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.reloadFromDisk()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: work)
        reloadWork = work
    }

    private func reloadFromDisk() {
        guard let url = currentURL else { return }

        guard let data = try? Data(contentsOf: url) else {
            // The file may have been atomically replaced by the editor.
            // Re-open the watcher so future saves are still detected.
            startWatcher()
            return
        }

        startWatcher()
        let markdown = String(decoding: data, as: UTF8.self)
        webView?.evaluateJavaScript(
            "renderFromApp(\(jsonString(markdown)))",
            completionHandler: nil
        )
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

        if let javascript = pendingRender {
            pendingRender = nil
            webView.evaluateJavaScript("renderFromApp(\(javascript))", completionHandler: nil)
        }
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.cancel)
            return
        }

        let scheme = url.scheme?.lowercased() ?? ""

        if navigationAction.navigationType == .linkActivated {
            if scheme == "http" || scheme == "https" || scheme == "mailto" {
                NSWorkspace.shared.open(url)
                decisionHandler(.cancel)
                return
            }

            if url.isFileURL, DropWebView.isMarkdown(url) {
                openFile(url)
                decisionHandler(.cancel)
                return
            }

            if scheme != "file" {
                decisionHandler(.cancel)
                return
            }
        }

        // Never let the embedded view navigate to remote content, including
        // redirects or script-triggered top-level navigations.
        if scheme == "http" || scheme == "https" {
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
