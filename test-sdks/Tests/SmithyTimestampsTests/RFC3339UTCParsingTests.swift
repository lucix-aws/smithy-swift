//
// Copyright Amazon.com Inc. or its affiliates.
// All Rights Reserved.
//
// SPDX-License-Identifier: Apache-2.0
//

@_spi(SmithyTimestamps) @testable import SmithyTimestamps
import XCTest

final class RFC3339UTCParsingTests: XCTestCase {

    /// The date Foundation's ISO 8601 parser gives for a validated date-time, which is what
    /// `Date(iso8601String:)` returned for every string before UTC date-times were converted directly.
    @available(macOS 12.0, *)
    private func referenceDate(_ string: String) -> Date? {
        guard let dateTime = RFC3339DateTime(string),
              let wholeSeconds = try? Date.ISO8601FormatStyle.iso8601WithoutFractionalSeconds.parse(
                dateTime.wholeSecondsString
              ) else { return nil }
        let totalMilliseconds = wholeSeconds.timeIntervalSince1970 * 1000 + Double(dateTime.milliseconds)
        return Date(timeIntervalSince1970: totalMilliseconds / 1000)
    }

    private func pad(_ value: Int, _ width: Int) -> String {
        let digits = String(value)
        return String(repeating: "0", count: max(0, width - digits.count)) + digits
    }

    private func dateTimeString(
        _ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int, _ second: Int, fraction: String = ""
    ) -> String {
        let time = "\(pad(hour, 2)):\(pad(minute, 2)):\(pad(second, 2))"
        return "\(pad(year, 4))-\(pad(month, 2))-\(pad(day, 2))T\(time)\(fraction)Z"
    }

    func test_utcDateTimes_matchFoundationParser() throws {
        guard #available(macOS 12.0, *) else { throw XCTSkip("ISO8601FormatStyle requires macOS 12") }
        var generator = SystemRandomNumberGenerator()
        var strings = [
            "1600-01-01T00:00:00Z", "1600-02-29T12:00:00Z", "1699-12-31T23:59:59Z", "1700-03-01T00:00:00Z",
            "1899-12-31T23:59:59.999Z", "1900-02-28T23:59:59Z", "1900-03-01T00:00:00Z", "1969-12-31T23:59:59.5Z",
            "1970-01-01T00:00:00Z", "1970-01-01T00:00:00.001Z", "2000-02-29T00:00:00Z", "2021-01-01T00:00:00.000Z",
            "2038-01-19T03:14:08Z", "2100-02-28T00:00:00Z", "2400-02-29T00:00:00Z", "9999-12-31T23:59:59.999999Z",
        ]
        for year in stride(from: 1600, through: 9999, by: 7) {
            let month = Int.random(in: 1...12, using: &generator)
            strings.append(dateTimeString(
                year, month, Int.random(in: 1...28, using: &generator),
                Int.random(in: 0...23, using: &generator), Int.random(in: 0...59, using: &generator),
                Int.random(in: 0...59, using: &generator),
                fraction: "." + pad(Int.random(in: 0...999, using: &generator), 3)
            ))
        }
        for month in 1...12 {
            strings.append(dateTimeString(2024, month, month == 2 ? 29 : 30, 23, 59, 59))
            strings.append(dateTimeString(2023, month, 1, 0, 0, 0))
        }
        for string in strings {
            XCTAssertNotNil(RFC3339DateTime(string)?.utcWholeSecondsSince1970, string)
            let date = Date(iso8601String: string)
            XCTAssertNotNil(date, string)
            XCTAssertEqual(date, referenceDate(string), string)
        }
    }

    func test_nonUTCOrEarlyDateTimes_areLeftToFoundationParser() throws {
        guard #available(macOS 12.0, *) else { throw XCTSkip("ISO8601FormatStyle requires macOS 12") }
        let strings = [
            "1599-12-31T23:59:59Z", "1582-10-15T00:00:00Z", "1000-06-15T12:00:00Z", "0001-01-01T00:00:00Z",
            "2021-01-01T00:00:00z", "2021-01-01T00:00:00+00:00", "2021-01-01T00:00:00.123-08:00",
        ]
        for string in strings {
            XCTAssertNil(RFC3339DateTime(string)?.utcWholeSecondsSince1970, string)
            XCTAssertEqual(Date(iso8601String: string), referenceDate(string), string)
        }
    }

    func test_utcDateTime_hasExactSeconds() {
        XCTAssertEqual(RFC3339DateTime("1970-01-01T00:00:00Z")?.utcWholeSecondsSince1970, 0)
        XCTAssertEqual(RFC3339DateTime("2021-01-01T00:00:00.000Z")?.utcWholeSecondsSince1970, 1_609_459_200)
        XCTAssertEqual(RFC3339DateTime("1600-01-01T00:00:00Z")?.utcWholeSecondsSince1970, -11_676_096_000)
        XCTAssertEqual(RFC3339DateTime("9999-12-31T23:59:59Z")?.utcWholeSecondsSince1970, 253_402_300_799)
        XCTAssertEqual(Date(iso8601String: "2021-01-01T00:00:00.250Z"), Date(timeIntervalSince1970: 1_609_459_200.25))
    }

    /// The seconds are `Int64` so that dates past 2038 don't overflow where `Int` is 32 bits (watchOS arm64_32).
    func test_utcDateTime_secondsBeyondInt32() {
        let seconds: Int64? = RFC3339DateTime("2099-01-01T00:00:00Z")?.utcWholeSecondsSince1970
        XCTAssertEqual(seconds, 4_070_908_800)
        XCTAssertGreaterThan(seconds ?? 0, Int64(Int32.max))
        XCTAssertEqual(Date(iso8601String: "2038-01-19T03:14:08Z"), Date(timeIntervalSince1970: 2_147_483_648))
        XCTAssertEqual(Date(iso8601String: "1901-12-13T20:45:51Z"), Date(timeIntervalSince1970: -2_147_483_649))
    }
}
