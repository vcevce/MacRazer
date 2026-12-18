// SPDX-License-Identifier: GPL-2.0-or-later
// Part of MacRazer, a control app for Razer mice on macOS. See LICENSE and NOTICE.md.

import SwiftUI

// What this module uses that macOS 12 doesn't have, each with what macOS 12 gets instead.
// The app's own copy is Sources/MacRazer/MacOS12Compat.swift: this module can't reach the app.

extension Task where Success == Never, Failure == Never {
    /// `Task.sleep(for:)` needs macOS 13. This waits the same number of seconds on macOS 12
    /// too. Nothing or less returns at once, and a cancelled task throws, as there.
    // idle: one wait, no repeat. The call inside is `sleep(nanoseconds:)`, not this function again.
    static func sleep(seconds: Double) async throws {
        // Capped well inside UInt64, so a huge or infinite wait can't trap the conversion.
        let nanoseconds = seconds > 0 ? UInt64(min(seconds * 1_000_000_000, 9e18)) : 0
        try await Task.sleep(nanoseconds: nanoseconds)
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

extension View {
    /// A text editor with no background or scroll bars of its own, on macOS 13 and later.
    /// macOS 12 has neither modifier, so the editor keeps its own background and scroll bars.
    @ViewBuilder
    func bareTextEditorCompat() -> some View {
        if #available(macOS 13, *) {
            scrollContentBackground(.hidden).scrollIndicators(.never)
        } else {
            self
        }
    }
}

/// SF Symbols this module uses that are newer than macOS 12's set, which would draw nothing
/// there. macOS 12 gets the closest older one. `fallbacks` lists those, for the test that
/// checks each name exists.
enum HolidaySymbol {
    /// SF Symbols 4 (macOS 13).
    static var trophy: String {
        if #available(macOS 13, *) { "trophy.fill" } else { "crown.fill" }
    }

    static let fallbacks = ["crown.fill"]
}
