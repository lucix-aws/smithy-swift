//
// Copyright Amazon.com Inc. or its affiliates.
// All Rights Reserved.
//
// SPDX-License-Identifier: Apache-2.0
//

import Foundation
@_spi(SmithyTimestamps) import SmithyTimestamps
import XCTest

final class IMFFixdateFormattingTests: XCTestCase {

    private let reference: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "EE, dd MMM yyyy HH:mm:ss zzz"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)!
        return formatter
    }()

    private func assertMatchesReference(_ seconds: TimeInterval, file: StaticString = #filePath, line: UInt = #line) {
        let date = Date(timeIntervalSince1970: seconds)
        XCTAssertEqual(
            TimestampFormatter(format: .httpDate).string(from: date),
            reference.string(from: date),
            "timeIntervalSince1970: \(seconds)",
            file: file,
            line: line
        )
    }

    func test_httpDate_formatsKnownDates() {
        let formatter = TimestampFormatter(format: .httpDate)
        XCTAssertEqual(formatter.string(from: Date(timeIntervalSince1970: 0)), "Thu, 01 Jan 1970 00:00:00 GMT")
        XCTAssertEqual(formatter.string(from: Date(timeIntervalSince1970: 1398796238)), "Tue, 29 Apr 2014 18:30:38 GMT")
        XCTAssertEqual(formatter.string(from: Date(timeIntervalSince1970: 951782400)), "Tue, 29 Feb 2000 00:00:00 GMT")
        XCTAssertEqual(formatter.string(from: Date(timeIntervalSince1970: 86399)), "Thu, 01 Jan 1970 23:59:59 GMT")
    }

    func test_httpDate_matchesDateFormatterAtRangeBoundaries() {
        let boundaries: [TimeInterval] = [
            -11_676_096_001, -11_676_096_000, -11_676_095_999, // around 1600-01-01
            -12_219_292_801, -12_219_292_800, // around the Gregorian cutover, 1582-10-15
            -62_135_596_801, -62_135_596_800, // around 0001-01-01
            -86_401, -86_400, -1, 0, 1, 86_399, 86_400,
            951_782_399, 951_782_400, 951_868_800, // 2000-02-29
            4_107_542_400, // 2100-03-01, not a leap year
            253_402_300_739, 253_402_300_740, 253_402_300_741, // around 9999-12-31T23:59:00Z
            253_402_300_799, 253_402_300_800, 253_402_300_801 // around 10000-01-01
        ]
        for seconds in boundaries {
            assertMatchesReference(seconds)
        }
    }

    func test_httpDate_matchesDateFormatterAcrossRange() {
        // Steps by a prime number of seconds so every weekday, month, hour, minute & second is visited.
        var seconds: TimeInterval = -11_676_096_000
        while seconds < 253_402_300_800 {
            assertMatchesReference(seconds)
            seconds += 86_400 * 397 + 3_607
        }
    }

    func test_httpDate_withFractionalSecondsStillUsesFractionalFormat() {
        let date = Date(timeIntervalSince1970: 1398796238.5)
        XCTAssertEqual(TimestampFormatter(format: .httpDate).string(from: date), "Tue, 29 Apr 2014 18:30:38.500 GMT")
    }
}
