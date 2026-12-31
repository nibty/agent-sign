// Can Tab reach a row of the page when the list at the side has the keyboard?
//   tab row|list [front]    who has the keyboard first; front: in an active window
import AppKit
import SwiftUI

let start = CommandLine.arguments[1], front = CommandLine.arguments.contains("front")

final class Opened: ObservableObject { @Published var rows: [Int] = [] }

struct Page: View {
    @ObservedObject var opened: Opened
    @FocusState private var row: Int?

    var body: some View {
        VStack {
            ForEach(0..<3) { i in
                Text("Row \(i)").frame(width: 200, height: 30)
                    .focusable(interactions: .edit)
                    .focused($row, equals: i)
                    .onKeyPress(keys: [.space, .return], phases: .down) { _ in opened.rows.append(i); return .handled }
            }
        }
    }
}

struct Root: View {
    let opened: Opened
    @State private var page: Int? = 0

    var body: some View {
        NavigationSplitView {
            List(selection: $page) { ForEach(0..<3) { Text("Page \($0)").tag($0) } }
        } detail: {
            Page(opened: opened)
        }
    }
}

@MainActor func list(in v: NSView) -> NSView? { v is NSTableView ? v : v.subviews.lazy.compactMap { list(in: $0) }.first }

let app = NSApplication.shared
app.setActivationPolicy(front ? .regular : .accessory)
let opened = Opened()
let w = NSWindow(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: false)
w.contentViewController = NSHostingController(rootView: Root(opened: opened))
w.setContentSize(NSSize(width: 700, height: 400))
if front { w.center(); app.activate(ignoringOtherApps: true) } else { w.setFrameOrigin(NSPoint(x: -20_000, y: -20_000)) }
w.makeKeyAndOrderFront(nil)

@MainActor func press(_ key: String, _ code: UInt16) {
    for type in [NSEvent.EventType.keyDown, .keyUp] {
        w.sendEvent(NSEvent.keyEvent(with: type, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: w.windowNumber, context: nil,
                                     characters: key, charactersIgnoringModifiers: key, isARepeat: false, keyCode: code)!)
    }
}

_ = Task { @MainActor in
    try? await Task.sleep(nanoseconds: 1_000_000_000)
    if start == "list", let l = w.contentView.flatMap(list(in:)) { w.makeFirstResponder(l) }
    try? await Task.sleep(nanoseconds: 200_000_000)
    let first = w.firstResponder.map { String(describing: type(of: $0)) } ?? "none"
    for _ in 0..<4 where opened.rows.isEmpty {
        press("\t", 48)
        try? await Task.sleep(nanoseconds: 150_000_000)
        press(" ", 49)
        try? await Task.sleep(nanoseconds: 150_000_000)
    }
    print("starts in the \(start), active window \(w.isKeyWindow): Tab and Space open a row: \(opened.rows.isEmpty ? "NO" : "yes") (first: \(first.prefix(40)))")
    exit(0)
}
app.run()
