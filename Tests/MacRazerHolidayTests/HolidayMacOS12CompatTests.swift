// SPDX-License-Identifier: GPL-2.0-or-later
// Part of MacRazer, a control app for Razer mice on macOS. See LICENSE and NOTICE.md.

import AppKit
import XCTest
@testable import MacRazerHoliday

/// The holiday module's macOS 12 stand-ins (its MacOS12Compat.swift). No test machine runs
/// macOS 12, so they are checked on the macOS the tests run on.
final class HolidayMacOS12CompatTests: XCTestCase {
    func testEveryFallbackSymbolExists() {
        // A misspelt name would draw nothing on macOS 12, the only place it is used.
        for name in HolidaySymbol.fallbacks + [HolidaySymbol.trophy] {
            XCTAssertNotNil(NSImage(systemSymbolName: name, accessibilityDescription: nil), name)
        }
    }

    func testASleepOfNothingOrLessOrNotANumberReturnsAtOnce() async throws {
        let started = Date()
        for seconds in [0, -5, -Double.infinity, Double.nan] { try await Task.sleep(seconds: seconds) }
        XCTAssertLessThan(Date().timeIntervalSince(started), 1)
    }

    func testAnEndlessSleepCanStillBeCancelled() async {
        // The conversion to nanoseconds must not trap on infinity, and a cancelled sleep throws.
        let sleeper = Task { try await Task.sleep(seconds: .infinity) }
        sleeper.cancel()
        let result = await sleeper.result
        XCTAssertThrowsError(try result.get()) { XCTAssertTrue($0 is CancellationError) }
    }
}
