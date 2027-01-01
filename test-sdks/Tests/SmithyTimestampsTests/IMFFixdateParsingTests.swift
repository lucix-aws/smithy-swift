//
// Copyright Amazon.com Inc. or its affiliates.
// All Rights Reserved.
//
// SPDX-License-Identifier: Apache-2.0
//

@_spi(SmithyTimestamps) @testable import SmithyTimestamps
import XCTest

final class IMFFixdateParsingTests: XCTestCase {

    /// The date the IMF-fixdate `DateFormatter`s give, which is what `Date(rfc5322String:)` returned for every
    /// string before whole-second GMT strings were converted directly.
    private func referenceDate(_ string: String) -> Date? {
        Date(
            from: string,
            formatters: [.rfc5322WithFractionalSeconds, .rfc5322WithoutFractionalSeconds]
        )?.roundedToMilliseconds
    }

    func test_wholeSecondGMTDates_matchDateFormatter() {
        var generator = SystemRandomNumberGenerator()
        var strings = [
            "Sat, 01 Jan 1600 00:00:00 GMT", "Tue, 29 Feb 1600 12:00:00 GMT", "Thu, 31 Dec 1699 23:59:59 GMT",
            "Sun, 31 Dec 1899 23:59:59 GMT", "Wed, 31 Dec 1969 23:59:59 GMT", "Thu, 01 Jan 1970 00:00:00 GMT",
            "Tue, 29 Feb 2000 00:00:00 GMT", "Fri, 01 Jan 2021 00:00:00 GMT", "Tue, 19 Jan 2038 03:14:08 GMT",
            "Fri, 31 Dec 9999 23:59:59 GMT",
        ]
        // Covers every weekday, month and many years, on both sides of 1970.  Before 1970 the formatter writes the
        // zone as `GMT+0`, which is replaced by the `GMT` that services send.
        for _ in 0..<2000 {
            let seconds = Int64.random(in: -11_676_096_000...253_402_300_799, using: &generator)
            let string = DateFormatter.rfc5322WithoutFractionalSeconds.string(
                from: Date(timeIntervalSince1970: TimeInterval(seconds))
            )
            strings.append(string.replacingOccurrences(of: "GMT+0", with: "GMT"))
        }
        for string in strings {
            let reference = referenceDate(string)
            XCTAssertNotNil(reference, string)
            XCTAssertNotNil(imfFixdateSecondsSince1970(string), string)
            XCTAssertEqual(Date(rfc5322String: string), reference, string)
        }
    }

    func test_exactSeconds() {
        XCTAssertEqual(imfFixdateSecondsSince1970("Thu, 01 Jan 1970 00:00:00 GMT"), 0)
        XCTAssertEqual(imfFixdateSecondsSince1970("Fri, 01 Jan 2021 00:00:00 GMT"), 1_609_459_200)
        XCTAssertEqual(imfFixdateSecondsSince1970("Tue, 29 Apr 2014 18:30:38 GMT"), 1_398_796_238)
        XCTAssertEqual(imfFixdateSecondsSince1970("Sat, 01 Jan 1600 00:00:00 GMT"), -11_676_096_000)
        XCTAssertEqual(imfFixdateSecondsSince1970("Fri, 31 Dec 9999 23:59:59 GMT"), 253_402_300_799)
        XCTAssertEqual(
            Date(rfc5322String: "Tue, 29 Apr 2014 18:30:38 GMT"), Date(timeIntervalSince1970: 1_398_796_238)
        )
    }

    /// The seconds are `Int64` so that dates past 2038 don't overflow where `Int` is 32 bits (watchOS arm64_32).
    func test_secondsBeyondInt32() {
        let seconds: Int64? = imfFixdateSecondsSince1970("Thu, 31 Dec 2099 23:59:59 GMT")
        XCTAssertEqual(seconds, 4_102_444_799)
        XCTAssertGreaterThan(seconds ?? 0, Int64(Int32.max))
        XCTAssertEqual(
            Date(rfc5322String: "Tue, 19 Jan 2038 03:14:08 GMT"), Date(timeIntervalSince1970: 2_147_483_648)
        )
        XCTAssertEqual(imfFixdateSecondsSince1970("Fri, 13 Dec 1901 20:45:51 GMT"), -2_147_483_649)
    }

    /// Strings outside the strict format, including those of the wrong length, are left to the `DateFormatter`.
    func test_otherStrings_areLeftToDateFormatter() {
        let strings = [
            "", "Fri", "Fri, 01 Jan 2021 00:00:00 GM", "Fri, 01 Jan 2021 00:00:00 GMTX",
            " Fri, 01 Jan 2021 00:00:00 GMT",
            "Fri, 01 Jan 2021 00:00:00.000 GMT", "Fri, 01 Jan 2021 00:00:00 UTC", "Fri, 01 Jan 2021 00:00:00 gmt",
            "fri, 01 Jan 2021 00:00:00 GMT", "Fri, 01 jan 2021 00:00:00 GMT", "Mon, 01 Jan 2021 00:00:00 GMT",
            "Fri, 1 Jan 2021 00:00:00 GMT", "Fri, 01 Jan 21 00:00:00 GMT", "Fri; 01 Jan 2021 00:00:00 GMT",
            "Thu, 29 Feb 2021 00:00:00 GMT", "Fri, 32 Jan 2021 00:00:00 GMT", "Fri, 00 Jan 2021 00:00:00 GMT",
            "Fri, 01 Jan 2021 24:00:00 GMT", "Fri, 01 Jan 2021 00:60:00 GMT", "Fri, 01 Jan 2021 00:00:60 GMT",
            "Fri, 01 Jan 2021 0a:00:00 GMT", "Fri, 01 Jan 1582 00:00:00 GMT", "Fri, 01 Jan 1599 00:00:00 GMT",
            "Fri, 01 Jan 2021 00:00:00 GMT\u{301}", "Fri, 01 Jän 2021 00:00:00 GMT",
        ]
        for string in strings {
            XCTAssertNil(imfFixdateSecondsSince1970(string), string)
            XCTAssertEqual(Date(rfc5322String: string), referenceDate(string), string)
        }
    }
}
