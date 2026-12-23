// 这是 JustLing 的主要代码。
// 选中文字后，程序会显示翻译或拼音。下面分别负责界面、选中文字和请求翻译。
import AppKit
import SwiftUI
import ApplicationServices
// 绘制翻译卡片：中文显示拼音，英文单词显示简短释义，句子显示完整翻译。
// 还没收到结果时，显示等待或错误提示。
struct Card: View {
    let source: String
    let result: Translation?
    let message: String?
    func compactMeaning(_ meaning: String) -> String {
        let first = meaning.split(whereSeparator: { $0.isNewline }).first.map(String.init) ?? meaning
        return String(first.prefix(40))
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack { Image(systemName: "text.magnifyingglass")
            Text("JustLing").font(.caption.weight(.semibold))
            Spacer() }.foregroundStyle(.secondary)
            if let r = result {
                if source.range(of: "\\p{script=Han}", options: .regularExpression) != nil {
                    let separator = Pinyin.isSingleWord(source) ? "  " : "\n"
                    (Text(source).foregroundColor(.secondary) + Text(separator + r.meaning))
                        .font(.system(size: 15))
                        .textSelection(.enabled)
                } else if source.split(whereSeparator: { $0.isWhitespace }).count == 1 {
                    Text("\(source) \(r.phonetic ?? "")  \(compactMeaning(r.meaning))").font(.system(size: 15))

                } else {
                    Text(source).font(.system(size: 14)).foregroundStyle(.secondary)
                    Divider()
                    Text(r.meaning).font(.system(size: 16)).textSelection(.enabled)
                    if let message { Text(message).font(.caption).foregroundStyle(.secondary) }
                    if let grammar = r.phrases, !grammar.isEmpty {
                        Divider()
                        Text("词句解析").font(.caption).foregroundStyle(.secondary)
                        VStack(alignment: .leading, spacing: 9) {
                            ForEach(Array(grammar.enumerated()), id: \.offset) { _, item in
                                HStack(alignment: .top, spacing: 8) {
                                    Text("•")
                                    (Text(item.phrase).bold() + Text("：" + item.explanation))
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }.font(.system(size: 13))
                    }
                }
            } else { Text(message ?? "正在翻译…").font(.system(size: 14)) }
        }.padding(20).frame(width: 480, alignment: .leading).background(.regularMaterial).clipShape(RoundedRectangle(cornerRadius: 16))
    }
}
// 管理菜单栏、浮窗和翻译任务。
// 菜单负责键盘选择，开关和文字区域都可以点击。
@MainActor final class TranslationRow: NSView {
    let toggle = NSSwitch()
    private let label = NSTextField(labelWithString: "JustLing")

    init() {
        super.init(frame: NSRect(x: 0, y: 0, width: 210, height: 36))
        label.font = .menuFont(ofSize: 0)
        label.sizeToFit()
        label.setAccessibilityElement(false)
        toggle.setAccessibilityLabel(label.stringValue)
        toggle.sizeToFit()
        addSubview(label)
        addSubview(toggle)
    }

    required init?(coder: NSCoder) { nil }

    override func layout() {
        super.layout()
        label.setFrameOrigin(NSPoint(x: 14, y: (bounds.midY - label.frame.height / 2).rounded()))
        toggle.setFrameOrigin(NSPoint(x: bounds.width - toggle.frame.width - 14,
                                      y: (bounds.midY - toggle.frame.height / 2).rounded()))
    }

    override func mouseDown(with event: NSEvent) {
        toggle.performClick(nil)
    }

    override func draw(_ dirtyRect: NSRect) {
        let selected = enclosingMenuItem?.isHighlighted == true
        label.textColor = selected ? .selectedMenuItemTextColor : .labelColor
        if selected {
            NSColor.selectedContentBackgroundColor.setFill()
            NSBezierPath(roundedRect: bounds.insetBy(dx: 5, dy: 1), xRadius: 6, yRadius: 6).fill()
        }
    }
}

// 每次选择都有一个编号，旧结果不能覆盖新选择。
@MainActor final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let translationRow = TranslationRow()
    var status: NSStatusItem!
    var panel: NSPanel?
    var monitors: [Any] = []
    var task: Task<Void, Never>?
    var generation = UUID()
    var paused = false
    var activationObserver: NSObjectProtocol?
    // 启动时创建菜单栏，并监听鼠标、按键和应用切换。
    // 切换应用或按退出快捷键时，关闭浮窗。
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        // 让菜单栏标识自动适配深浅色背景。
        if let logo = NSImage(named: "JLTemplate") {
            logo.isTemplate = true
            logo.size = NSSize(width: 24, height: 13.6)
            logo.accessibilityDescription = "JustLing"
            status.button?.image = logo
        } else {
            status.button?.title = "JL"
        }
        let menu = NSMenu()
        menu.delegate = self
        let translationItem = NSMenuItem(title: "JustLing", action: #selector(togglePause), keyEquivalent: "")
        translationItem.target = self
        translationItem.view = translationRow
        translationRow.toggle.target = self
        translationRow.toggle.action = #selector(togglePause)
        menu.addItem(translationItem)
        syncTranslationSwitch()
        menu.addItem(NSMenuItem.separator())
        menu.addItem(withTitle: "检查权限 / 打开设置", action: #selector(permission), keyEquivalent: "").target = self
        menu.addItem(withTitle: "离线翻译 · Qwen3.5 4B", action: nil, keyEquivalent: "")
        menu.addItem(NSMenuItem.separator())
        menu.addItem(withTitle: "退出", action: #selector(quit), keyEquivalent: "").target = self
        status.menu = menu
        activationObserver = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.dismiss() }
        }
        if let m = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .leftMouseUp, .keyDown], handler: { [weak self] event in
            Task { @MainActor in self?.handle(event) }
        }) { monitors.append(m) }
        if let m = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown], handler: { [weak self] event in
            if event.type == .keyDown && (event.keyCode == 53 || (event.keyCode == 48 && event.modifierFlags.contains(.command))) { self?.dismiss() }
            return event
        }) { monitors.append(m) }
    }
    // 辅助功能权限需要用户在系统设置中开启。
    @objc func permission() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
    func menuWillOpen(_ menu: NSMenu) {
        syncTranslationSwitch()
    }

    func menu(_ menu: NSMenu, willHighlight item: NSMenuItem?) {
        translationRow.needsDisplay = true
    }

    private func syncTranslationSwitch() {
        translationRow.toggle.state = paused ? .off : .on
        status.button?.appearsDisabled = paused
    }

    @objc func togglePause() {
        paused.toggle()
        dismiss()
        syncTranslationSwitch()
    }
    @objc func quit() { NSApp.terminate(nil) }
    // 关闭浮窗，并取消当前翻译，避免旧结果再次弹出来。
    func dismiss() { generation = UUID()
    task?.cancel()
    panel?.orderOut(nil) }
    // 鼠标松开后，稍等一下再读取选中文字。
    // 有权限且没有暂停时，请求翻译；中英混合时提示重新选择。
    func handle(_ event: NSEvent) {
        if event.type == .keyDown { if event.keyCode == 53 || (event.keyCode == 48 && event.modifierFlags.contains(.command)) { dismiss() }
        return }
        if event.type == .leftMouseDown { dismiss()
        return }
        guard !paused, AXIsProcessTrusted() else { return }
        let originPID = NSWorkspace.shared.frontmostApplication?.processIdentifier
        let requestGeneration = generation
        let point = NSEvent.mouseLocation
        if NSScreen.screens.contains(where: { $0.frame.contains(point) && point.y >= $0.visibleFrame.maxY }) { return }
        task = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(100))
            guard !Task.isCancelled, generation == requestGeneration, NSWorkspace.shared.frontmostApplication?.processIdentifier == originPID, let (text, rect) = selection() else { return }
            let id = UUID()
            generation = id
            let anchor = rect.map { CGPoint(x: $0.minX, y: $0.minY) } ?? point
            show(text, nil, nil, anchor)
            do {
                let result = try await translate(text) { partial in
                    guard self.generation == id, !Task.isCancelled else { return }
                    self.show(text, partial, "正在解析词句…", anchor)
                }
                guard generation == id, !Task.isCancelled else { return }
                show(text, result, nil, anchor)
            } catch {
                guard generation == id, !Task.isCancelled else { return }
                show(text, nil, error.localizedDescription, anchor)
            }
        }
    }
    // 向当前应用查找选中文字。
    // 先检查焦点和鼠标所在位置，找不到就继续检查上层区域，最多检查 32 处。
    func selection() -> (String, CGRect?)? {
        guard let app = NSWorkspace.shared.frontmostApplication, app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return nil }
        let ax = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(ax, 0.3)
        if app.bundleIdentifier?.hasPrefix("com.google.Chrome") == true {
            // 让 Chrome 提供可读取的界面内容。
            AXUIElementSetAttributeValue(ax, "AXManualAccessibility" as CFString, kCFBooleanTrue)
            AXUIElementSetAttributeValue(ax, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue)
        }
        var candidates: [AXUIElement] = []
        var focused: CFTypeRef?
        if AXUIElementCopyAttributeValue(ax, kAXFocusedUIElementAttribute as CFString, &focused) == .success, let focused {
            candidates.append(focused as! AXUIElement)
        }
        let point = NSEvent.mouseLocation
        let top = NSScreen.screens.first?.frame.maxY ?? 0
        var hit: AXUIElement?
        if AXUIElementCopyElementAtPosition(ax, Float(point.x), Float(top - point.y), &hit) == .success, let hit {
            candidates.append(hit)
        }
        // 网页选中文字可能在其他区域，不能只检查当前焦点。
        var cursor = 0
        while cursor < candidates.count && cursor < 32 {
            let current = candidates[cursor]
            if let result = readSelection(current) { return result }
            var parent: CFTypeRef?
            if AXUIElementCopyAttributeValue(current, kAXParentAttribute as CFString, &parent) == .success, let parent {
                let ancestor = parent as! AXUIElement
                if !candidates.contains(where: { CFEqual($0, ancestor) }) { candidates.append(ancestor) }
            }
            cursor += 1
        }
        return nil
    }
    // 从一个界面区域取出选中文字，并尝试获取文字的位置。
    // 过滤空白内容；拿不到位置时，后面会用鼠标位置显示浮窗。
    func readSelection(_ element: AXUIElement) -> (String, CGRect?)? {
        var value: CFTypeRef?
        var raw: String?
        if AXUIElementCopyAttributeValue(element, kAXSelectedTextAttribute as CFString, &value) == .success {
            raw = value as? String
        }
        // 有些编辑器只提供全文和选中范围，需要自己截取文字。
        if raw == nil {
            var selectedRange: CFTypeRef?
            var fullValue: CFTypeRef?
            if AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &selectedRange) == .success,
               let selectedRange, CFGetTypeID(selectedRange) == AXValueGetTypeID(),
               AXUIElementCopyAttributeValue(element, kAXValueAttribute as CFString, &fullValue) == .success,
               let full = fullValue as? String {
                var range = CFRange()
                if AXValueGetValue(selectedRange as! AXValue, .cfRange, &range), range.location >= 0, range.length > 0,
                   range.location <= (full as NSString).length, range.length <= (full as NSString).length - range.location {
                    raw = (full as NSString).substring(with: NSRange(location: range.location, length: range.length))
                }
            }
        }
        guard let raw else { return nil }
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, containsChinese(text) || containsEnglish(text) else { return nil }
        var range: CFTypeRef?
        var bounds: CFTypeRef?
        var rect: CGRect?
        if AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &range) == .success, let range,
           AXUIElementCopyParameterizedAttributeValue(element, kAXBoundsForRangeParameterizedAttribute as CFString, range, &bounds) == .success, let bounds, CFGetTypeID(bounds) == AXValueGetTypeID() {
            var r = CGRect.zero
            if AXValueGetValue(bounds as! AXValue, .cgRect, &r), !r.isEmpty {
                let top = NSScreen.screens.first?.frame.maxY ?? 0
                rect = CGRect(x: r.minX, y: top - r.maxY, width: r.width, height: r.height)
            }
        }
        return (text, rect)
    }
    // 显示或更新翻译浮窗，不抢走当前应用的输入焦点。
    // 内容太长可以滚动，窗口位置尽量保持在屏幕内。
    func show(_ text: String, _ result: Translation?, _ message: String?, _ anchor: CGPoint) {
        if panel == nil {
            panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            panel?.level = .floating
            panel?.isOpaque = false
            panel?.backgroundColor = .clear
            panel?.hasShadow = true
            panel?.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        }
        let host = NSHostingView(rootView: Card(source: text, result: result, message: message))
        let size = host.fittingSize
        let screen = NSScreen.screens.first(where: { $0.frame.contains(anchor) }) ?? NSScreen.main!
        let area = screen.visibleFrame
        let height = min(size.height, area.height - 24)
        let scroll = NSScrollView(frame: CGRect(x: 0, y: 0, width: size.width, height: height))
        scroll.documentView = host
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        host.frame = CGRect(origin: .zero, size: size)
        panel?.contentView = scroll
        panel?.setFrame(CGRect(x: max(area.minX + 12, min(anchor.x, area.maxX - size.width - 12)), y: max(area.minY + 12, min(anchor.y - height - 10, area.maxY - height - 12)), width: size.width, height: height), display: true)
        panel?.orderFrontRegardless()
    }
    // 检查文字里有没有汉字或英文字母，用来选择处理方式。
    func containsChinese(_ text: String) -> Bool {
        text.range(of: "\\p{script=Han}", options: .regularExpression) != nil
    }
    func containsEnglish(_ text: String) -> Bool {
        text.range(of: "[A-Za-z]", options: .regularExpression) != nil
    }
    // 中文在本机转拼音，英文交给本机模型。
    func translate(_ text: String, preview: @MainActor (Translation) -> Void) async throws -> Translation {
        if containsChinese(text) {
            if containsEnglish(text) {
                throw TranslationError.message("中英混合，请仅选择中文或英文。")
            }
            let reading = await Task.detached(priority: .userInitiated) { Pinyin.convert(text) }.value
            return Translation(phonetic: nil, partOfSpeech: nil, meaning: reading, phrases: nil, correction: nil)
        }
        return try await LocalTranslation.translate(text, preview: preview)
    }
}
// 程序从这里启动：设置好管理对象，然后持续等待用户操作。
@main
enum JustLingApp {
    @MainActor static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}
