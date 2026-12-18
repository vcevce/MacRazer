// SPDX-License-Identifier: GPL-2.0-or-later
// Part of MacRazer, a control app for Razer mice on macOS. See LICENSE and NOTICE.md.

import AppKit
import SwiftUI

// What the app uses that macOS 12 doesn't have, each with what macOS 12 gets instead. Like
// MacOS13Compat.swift, one step further back. The holiday module has its own copy of the few
// it needs (Sources/MacRazerHoliday/MacOS12Compat.swift): it can't reach the app.

extension Task where Success == Never, Failure == Never {
    /// `Task.sleep(for:)` needs macOS 13. This waits the same number of seconds on macOS 12
    /// too. Nothing or less returns at once, and a cancelled task throws, as there.
    // idle: one wait, no repeat. The call inside is `sleep(nanoseconds:)`, not this function again.
    static func sleep(seconds: Double) async throws {
        try await Task.sleep(nanoseconds: SleepCompat.nanoseconds(seconds))
    }
}

enum SleepCompat {
    /// Seconds as the nanoseconds `Task.sleep(nanoseconds:)` takes: zero for nothing, less
    /// than nothing or not a number, and capped well inside `UInt64` so a huge or infinite
    /// wait can't trap the conversion.
    static func nanoseconds(_ seconds: Double) -> UInt64 {
        seconds > 0 ? UInt64(min(seconds * 1_000_000_000, 9e18)) : 0
    }
}

/// A value that is only read or changed while holding a lock: what the app used
/// `OSAllocatedUnfairLock` for, which needs macOS 13.
final class Locked<State>: @unchecked Sendable {
    private let lock = NSLock()
    private var state: State

    init(initialState: State) { state = initialState }

    func withLock<Result>(_ body: (inout State) throws -> Result) rethrows -> Result {
        lock.lock()
        defer { lock.unlock() }
        return try body(&state)
    }
}

extension View {
    /// `keyboardShortcut(_:)` with a shortcut that may be nil, which needs macOS 12.3. Before
    /// that, a nil shortcut leaves the modifier off.
    @ViewBuilder
    func keyboardShortcutCompat(_ shortcut: KeyboardShortcut?) -> some View {
        if #available(macOS 12.3, *) {
            keyboardShortcut(shortcut)
        } else if let shortcut {
            keyboardShortcut(shortcut)
        } else {
            self
        }
    }

    /// `contentTransition(.numericText())` on macOS 13 and later. macOS 12 swaps the text
    /// without it.
    @ViewBuilder
    func numericTextTransitionCompat() -> some View {
        if #available(macOS 13, *) { contentTransition(.numericText()) } else { self }
    }

    /// `contentTransition(.opacity)` on macOS 13 and later. macOS 12 swaps the text without it.
    @ViewBuilder
    func opacityTransitionCompat() -> some View {
        if #available(macOS 13, *) { contentTransition(.opacity) } else { self }
    }

    /// `scrollContentBackground(.hidden)` on macOS 13 and later. macOS 12 has no way to take
    /// a text editor's own background away, so it stays.
    @ViewBuilder
    func hiddenScrollBackgroundCompat() -> some View {
        if #available(macOS 13, *) { scrollContentBackground(.hidden) } else { self }
    }

    /// Calls `action` with this view's height, first when it appears and then whenever it
    /// changes: `onGeometryChange(for:of:action:)`, which needs macOS 13, for the one thing
    /// the app asks it.
    @ViewBuilder
    func onHeightChangeCompat(_ action: @escaping (CGFloat) -> Void) -> some View {
        if #available(macOS 13, *) {
            onGeometryChange(for: CGFloat.self, of: { $0.size.height }, action: action)
        } else {
            background(GeometryReader { geo in
                Color.clear
                    .onAppear { action(geo.size.height) }
                    .onChange(of: geo.size.height) { action($0) }
            })
        }
    }
}

/// `Link` with a label of its own, on macOS 13 and later. macOS 12 colours everything in a
/// link's label from the link colour, so `.primary`, `.secondary` and `.tertiary` text came
/// out blue whatever the button style. There it is a button that opens the address.
struct LinkCompat<Label: View>: View {
    let destination: URL
    @ViewBuilder let label: () -> Label
    @Environment(\.openURL) private var openURL

    var body: some View {
        if #available(macOS 13, *) {
            Link(destination: destination, label: label)
        } else {
            Button { openURL(destination) } label: { label() }
        }
    }
}

/// `ViewThatFits` on macOS 13 and later: `preferred` when it fits along `axes`, else
/// `fallback`. macOS 12 can't ask which fits, so it always gets `fallback`, the one that copes
/// with any space.
struct FittingViewCompat<Preferred: View, Fallback: View>: View {
    let axes: Axis.Set
    @ViewBuilder let preferred: () -> Preferred
    @ViewBuilder let fallback: () -> Fallback

    init(in axes: Axis.Set, @ViewBuilder preferred: @escaping () -> Preferred,
         @ViewBuilder fallback: @escaping () -> Fallback) {
        self.axes = axes
        self.preferred = preferred
        self.fallback = fallback
    }

    var body: some View {
        if #available(macOS 13, *) {
            ViewThatFits(in: axes) {
                preferred()
                fallback()
            }
        } else {
            fallback()
        }
    }
}

/// `FlowLayout` on macOS 13 and later. macOS 12 has no `Layout` protocol, so it gets
/// `LegacyFlow`, which wraps the same way.
struct FlowCompat<Content: View>: View {
    var spacing: CGFloat = 6
    @ViewBuilder let content: () -> Content

    var body: some View {
        if #available(macOS 13, *) {
            FlowLayout(spacing: spacing) { content() }
        } else {
            LegacyFlow(spacing: spacing, content: content)
        }
    }
}

/// A left-aligned flow of views in rows, for macOS 12: each view goes after the one before,
/// or at the start of a new row when it wouldn't fit the width.
///
/// It is the way this was done before `Layout`: every view sits in one `ZStack`, pushed to its
/// place by alignment guides, which SwiftUI asks for in order. Two differences from
/// `FlowLayout`: a row's views line up at their tops rather than their middles, and one view
/// wider than the whole width isn't cut down to it.
struct LegacyFlow<Content: View>: View {
    var spacing: CGFloat = 6
    @ViewBuilder let content: () -> Content
    /// The rows' height, known once they are laid out: a `GeometryReader` takes whatever
    /// height it is given, so it is told.
    @State private var height: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            _VariadicView.Tree(LegacyFlowRows(width: geo.size.width, spacing: spacing)) { content() }
                .onHeightChangeCompat { height = $0 }
        }
        .frame(height: height)
    }
}

/// Where `LegacyFlow` puts the next view. Pure, so the wrapping is tested without a view.
struct LegacyFlowCursor {
    let width: CGFloat
    let spacing: CGFloat
    private var x: CGFloat = 0
    private var y: CGFloat = 0
    private var rowHeight: CGFloat = 0

    init(width: CGFloat, spacing: CGFloat) {
        self.width = width
        self.spacing = spacing
    }

    /// The top left corner for a view of `size`, after every view placed before it.
    mutating func place(_ size: CGSize) -> CGPoint {
        if x > 0, x + size.width > width {
            x = 0
            y += rowHeight + spacing
            rowHeight = 0
        }
        let origin = CGPoint(x: x, y: y)
        x += size.width + spacing
        rowHeight = max(rowHeight, size.height)
        return origin
    }
}

private struct LegacyFlowRows: _VariadicView_MultiViewRoot {
    let width: CGFloat
    let spacing: CGFloat

    /// One layout pass's cursor and the place it gave the view being asked about. A class
    /// because the alignment guides below are closures that share and change it.
    private final class Pass {
        var cursor: LegacyFlowCursor
        var origin = CGPoint.zero
        init(width: CGFloat, spacing: CGFloat) { cursor = LegacyFlowCursor(width: width, spacing: spacing) }
    }

    func body(children: _VariadicView.Children) -> some View {
        let pass = Pass(width: width, spacing: spacing)
        let last = children.last?.id
        return ZStack(alignment: .topLeading) {
            ForEach(children) { child in
                child
                    // SwiftUI asks each view for its leading guide and then its top guide, view
                    // by view. A guide is how far the view's edge sits from the stack's, so a
                    // view goes right and down by the negative of its place.
                    .alignmentGuide(.leading) { dimensions in
                        pass.origin = pass.cursor.place(CGSize(width: dimensions.width, height: dimensions.height))
                        return -pass.origin.x
                    }
                    .alignmentGuide(.top) { _ in
                        let y = pass.origin.y
                        // After the last view, start over: the next layout pass asks again
                        // from the first.
                        if child.id == last {
                            pass.cursor = LegacyFlowCursor(width: width, spacing: spacing)
                        }
                        return -y
                    }
            }
        }
    }
}
