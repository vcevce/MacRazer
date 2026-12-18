// SPDX-License-Identifier: GPL-2.0-or-later
// Part of MacRazer, a control app for Razer mice on macOS. See LICENSE and NOTICE.md.

import AppKit
import XCTest
@testable import MacRazer

/// What stands in on macOS 12 for the macOS 13 calls the app used (MacOS12Compat.swift). No
/// test machine runs macOS 12, so the parts with any logic in them are tested as plain values.
final class SleepCompatTests: XCTestCase {
    func testSecondsBecomeNanoseconds() {
        XCTAssertEqual(SleepCompat.nanoseconds(1.5), 1_500_000_000)
    }

    func testNothingOrLessOrNotANumberIsNoWait() {
        for seconds in [0, -1, -Double.infinity, Double.nan] {
            XCTAssertEqual(SleepCompat.nanoseconds(seconds), 0, "\(seconds)")
        }
    }

    func testAnEndlessWaitIsCappedRatherThanTrappingTheConversion() {
        XCTAssertEqual(SleepCompat.nanoseconds(.infinity), 9_000_000_000_000_000_000)
        XCTAssertEqual(SleepCompat.nanoseconds(.greatestFiniteMagnitude), 9_000_000_000_000_000_000)
    }

    func testACancelledSleepThrowsAsTheMacOS13OneDoes() async {
        let sleeper = Task { try await Task.sleep(seconds: 600) }
        sleeper.cancel()
        let result = await sleeper.result
        XCTAssertThrowsError(try result.get()) { XCTAssertTrue($0 is CancellationError) }
    }
}

final class LockedTests: XCTestCase {
    func testWithLockHandsBackWhatTheBodyReturns() {
        let names = Locked(initialState: ["a": 1])
        XCTAssertEqual(names.withLock { $0["a"] }, 1)
    }

    func testAChangeMadeInOneCallIsSeenByTheNext() {
        let names = Locked<[String: Int]>(initialState: [:])
        names.withLock { $0["b"] = 2 }
        XCTAssertEqual(names.withLock { $0 }, ["b": 2])
    }

    func testChangesFromManyThreadsAreAllCounted() {
        let count = Locked(initialState: 0)
        DispatchQueue.concurrentPerform(iterations: 2000) { _ in count.withLock { $0 += 1 } }
        XCTAssertEqual(count.withLock { $0 }, 2000)
    }
}

/// The macOS 12 stand-in for `FlowLayout`: where each view goes.
final class LegacyFlowCursorTests: XCTestCase {
    private let chip = CGSize(width: 60, height: 20)

    func testTheFirstViewGoesAtTheStart() {
        var cursor = LegacyFlowCursor(width: 200, spacing: 6)
        XCTAssertEqual(cursor.place(chip), .zero)
    }

    func testViewsThatFitShareARowWithTheSpacingBetween() {
        var cursor = LegacyFlowCursor(width: 200, spacing: 6)
        let origins = (0..<3).map { _ in cursor.place(chip) }
        XCTAssertEqual(origins, [CGPoint(x: 0, y: 0), CGPoint(x: 66, y: 0), CGPoint(x: 132, y: 0)])
    }

    func testAViewThatWouldPassTheWidthStartsTheNextRow() {
        var cursor = LegacyFlowCursor(width: 200, spacing: 6)
        for _ in 0..<3 { _ = cursor.place(chip) }
        // 132 + 60 fits in 200 exactly as 192, so three share a row and the fourth wraps.
        XCTAssertEqual(cursor.place(chip), CGPoint(x: 0, y: 26))
    }

    func testAViewEndingExactlyAtTheWidthStillFits() {
        var cursor = LegacyFlowCursor(width: 126, spacing: 6)
        _ = cursor.place(chip)
        XCTAssertEqual(cursor.place(chip), CGPoint(x: 66, y: 0))
    }

    func testTheNextRowStartsBelowTheTallestViewOfTheRow() {
        var cursor = LegacyFlowCursor(width: 130, spacing: 6)
        _ = cursor.place(CGSize(width: 60, height: 20))
        _ = cursor.place(CGSize(width: 60, height: 34))
        XCTAssertEqual(cursor.place(chip), CGPoint(x: 0, y: 40))
    }

    func testAViewWiderThanTheWholeWidthGetsARowOfItsOwn() {
        var cursor = LegacyFlowCursor(width: 100, spacing: 6)
        XCTAssertEqual(cursor.place(CGSize(width: 150, height: 20)), .zero, "first: nowhere better to go")
        XCTAssertEqual(cursor.place(CGSize(width: 150, height: 20)), CGPoint(x: 0, y: 26))
        XCTAssertEqual(cursor.place(chip), CGPoint(x: 0, y: 52))
    }
}

/// A macOS 12 window can't be glass, so it takes the solid look of the same theme.
final class SolidLookTests: XCTestCase {
    func testEveryGlassLookHasTheSolidLookOfItsTheme() {
        XCTAssertEqual(PopoverLook.lightGlass.solid, .solidLight)
        XCTAssertEqual(PopoverLook.darkGlass.solid, .solidDark)
        XCTAssertEqual(PopoverLook.greenGlass.solid, .solidGreen)
    }

    func testASolidLookStaysAsItIs() {
        for look in PopoverLook.allCases where !look.isGlass { XCTAssertEqual(look.solid, look) }
    }

    func testTheSolidLookKeepsLightOrDarkAndAlwaysHasAnOpaqueColour() {
        for look in PopoverLook.allCases {
            XCTAssertEqual(look.solid.isDark, look.isDark, "\(look)")
            XCTAssertEqual(look.solid.backdropColor?.alphaComponent, 1, "\(look)")
        }
    }
}
