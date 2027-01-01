/*
 * Copyright Amazon.com, Inc. or its affiliates. All Rights Reserved.
 * SPDX-License-Identifier: Apache-2.0.
 */

import struct Foundation.Date
import class Foundation.DateFormatter
import struct Foundation.Locale
import struct Foundation.TimeZone

typealias DateFormatter = Foundation.DateFormatter

@_spi(SmithyTimestamps)
extension DateFormatter {
    /// A date formatter that converts between dates and the IMF-fixdate, with fractional seconds, string representation in RFC 7231#section-7.1.1.1 (for example, Sun, 02 Jan 2000 20:34:56.000 GMT)
    /// https://tools.ietf.org/html/rfc7231.html#section-7.1.1.1
    static let rfc5322WithFractionalSeconds = DateFormatter(fixedFormat: "EE, dd MMM yyyy HH:mm:ss.SSS zzz")

    /// A date formatter that converts between dates and the IMF-fixdate, without fractional seconds, string representation in RFC 7231#section-7.1.1.1 (for example, Tue, 29 Apr 2014 18:30:38 GMT)
    /// https://tools.ietf.org/html/rfc7231.html#section-7.1.1.1
    static let rfc5322WithoutFractionalSeconds = DateFormatter(fixedFormat: "EE, dd MMM yyyy HH:mm:ss zzz")

    /// Used only on platforms where `Date.ISO8601FormatStyle` is unavailable (macOS 11).
    ///
    /// A date formatter that converts between dates and the ISO8601 string representation using the date-time production in RFC3339 section 5.6 with no UTC offset and with fractional seconds (for example, 1985-04-12T23:20:50.52Z)
    /// https://xml2rfc.tools.ietf.org/public/rfc/html/rfc3339.html#anchor14
    static let iso8601DateFormatterWithFractionalSeconds = DateFormatter(
        fixedFormat: "yyyy-MM-dd'T'HH:mm:ss.SSSZZZZZ"
    )

    /// Used only on platforms where `Date.ISO8601FormatStyle` is unavailable (macOS 11).
    ///
    /// A date formatter that converts between dates and the ISO8601 string representation using the date-time production in RFC3339 section 5.6 with no UTC offset and without fractional seconds (for example, 1985-04-12T23:20:50Z)
    /// https://xml2rfc.tools.ietf.org/public/rfc/html/rfc3339.html#anchor14
    static let iso8601DateFormatterWithoutFractionalSeconds = DateFormatter(
        fixedFormat: "yyyy-MM-dd'T'HH:mm:ssZZZZZ"
    )

    /// Creates a date formatter with a fixed format.
    /// The formatter's locale will be set to `en_US_POSIX` and the time zone to `UTC`
    ///
    /// For more information, see the _Working With Fixed Format Date Representations_ section in:
    ///  https://developer.apple.com/documentation/foundation/dateformatter
    private convenience init(fixedFormat dateFormat: String) {
        self.init()
        self.dateFormat = dateFormat
        self.locale = Locale(identifier: "en_US_POSIX")
        self.timeZone = TimeZone(secondsFromGMT: 0)!
    }
}

@_spi(SmithyTimestamps)
extension Date {
    /// ISO8601 formatting & parsing using `DateFormatter`, for platforms where
    /// `Date.ISO8601FormatStyle` is unavailable (macOS 11).
    func legacyISO8601WithFractionalSeconds() -> String {
        DateFormatter.iso8601DateFormatterWithFractionalSeconds.string(from: self)
    }

    func legacyISO8601WithoutFractionalSeconds() -> String {
        DateFormatter.iso8601DateFormatterWithoutFractionalSeconds.string(from: self)
    }

    init?(legacyISO8601String string: String) {
        self.init(
            from: string,
            formatters: [
                .iso8601DateFormatterWithFractionalSeconds,
                .iso8601DateFormatterWithoutFractionalSeconds
            ]
        )
    }

    /// Creates a date from an IMF-fixdate string per RFC 7231#section-7.1.1.1, with or without fractional seconds.
    ///
    /// The date is rounded to milliseconds so the same instant parsed from date-time & http-date compares equal.
    /// Returns `nil` if the string is not a valid IMF-fixdate.
    init?(rfc5322String string: String) {
        if let seconds = imfFixdateSecondsSince1970(string) {
            self = Date(timeIntervalSince1970: Double(seconds))
            return
        }
        guard let date = Date(
            from: string,
            formatters: [
                .rfc5322WithFractionalSeconds,
                .rfc5322WithoutFractionalSeconds
            ]
        ) else { return nil }
        self = date.roundedToMilliseconds
    }

    /// Creates a date from a string using the given formatters.
    /// The date returned will be from the first formatter, in the given formatters list, that is able to successfully convert the date to a string.
    /// Returns `nil` if the none of the given formatters were able to create a date from the given string or if formatters is empty.
    init?(from string: String, formatters: [DateFormatter]) {
        // On Linux, DateFormatter crashes when a combining character follows the part of the string that it parsed.
        // Only ASCII characters are used in the supported formats.
        guard string.utf8.allSatisfy({ $0 < 0x80 }) else { return nil }
        for formatter in formatters {
            if let date = formatter.date(from: string) {
                self = date
                return
            }
        }
        return nil
    }

    /// Returns a string representation of the date in the IMF-fixdate, with fractional seconds, format in RFC 7231#section-7.1.1.1 (for example, Sun, 02 Jan 2000 20:34:56.000 GMT)
    func rfc5322WithFractionalSeconds() -> String {
        let formatter = DateFormatter.rfc5322WithFractionalSeconds
        return formatter.string(from: self)
    }
    /// Returns a string representation of the date in the  IMF-fixdate, without fractional seconds, format in RFC 7231#section-7.1.1.1 (for example, Tue, 29 Apr 2014 18:30:38 GMT)
    func rfc5322WithoutFractionalSeconds() -> String {
        if let string = imfFixdate(self) { return string }
        let formatter = DateFormatter.rfc5322WithoutFractionalSeconds
        return formatter.string(from: self)
    }
}

private let imfDayNames = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"].map { Array($0.utf8) }
private let imfMonthNames = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    .map { Array($0.utf8) }

private let imfGMTSuffix = Array(" GMT".utf8)

/// The whole seconds since the Unix epoch of a string that is exactly a whole-second IMF-fixdate in the `GMT`
/// zone, i.e. `Tue, 29 Apr 2014 18:30:38 GMT`, in the years 1600 through 9999.
///
/// Returns `nil` for any other string, including one whose day name doesn't match its date, so that the
/// `DateFormatter` decides how to read it.  Before 1600, Foundation's Gregorian calendar switches to the Julian
/// calendar.  `Int64` because `Int` is 32 bits on watchOS arm64_32 and cannot hold dates after
/// 2038-01-19T03:14:07Z.
func imfFixdateSecondsSince1970(_ string: String) -> Int64? {
    var string = string
    return string.withUTF8 { bytes -> Int64? in
        // Every index read below is less than 29.
        guard bytes.count == 29 else { return nil }
        func number(at index: Int, count: Int) -> Int? {
            var value = 0
            for i in index..<(index + count) {
                let digit = Int(bytes[i]) - 0x30
                guard (0...9).contains(digit) else { return nil }
                value = value * 10 + digit
            }
            return value
        }
        func matches(_ expected: [UInt8], at index: Int) -> Bool {
            expected.indices.allSatisfy { bytes[index + $0] == expected[$0] }
        }
        guard let weekday = imfDayNames.firstIndex(where: { matches($0, at: 0) }),
              bytes[3] == UInt8(ascii: ","), bytes[4] == UInt8(ascii: " "),
              let day = number(at: 5, count: 2), bytes[7] == UInt8(ascii: " "),
              let monthIndex = imfMonthNames.firstIndex(where: { matches($0, at: 8) }), bytes[11] == UInt8(ascii: " "),
              let year = number(at: 12, count: 4), bytes[16] == UInt8(ascii: " "),
              let hour = number(at: 17, count: 2), bytes[19] == UInt8(ascii: ":"),
              let minute = number(at: 20, count: 2), bytes[22] == UInt8(ascii: ":"),
              let second = number(at: 23, count: 2), matches(imfGMTSuffix, at: 25)
        else { return nil }
        let month = monthIndex + 1
        guard year >= 1600, (1...RFC3339DateTime.daysInMonth(month, year: year)).contains(day),
              (0...23).contains(hour), (0...59).contains(minute), (0...59).contains(second)
        else { return nil }
        let days = RFC3339DateTime.daysSince1970(year: year, month: month, day: day)
        // 1970-01-01 was a Thursday.
        guard ((days + 4) % 7 + 7) % 7 == weekday else { return nil }
        return Int64(days) * 86_400 + Int64(hour * 3600 + minute * 60 + second)
    }
}

/// Formats a date with whole seconds as an IMF-fixdate, i.e. `Tue, 29 Apr 2014 18:30:38 GMT`, without a
/// `DateFormatter`.
///
/// Returns `nil` for a date with fractional seconds, or before 1970 or in the last minute of 9999, where the
/// formatter writes the time zone as `GMT+0` because ICU maps UTC to the `GMT` metazone only in between.
private func imfFixdate(_ date: Date) -> String? {
    let interval = date.timeIntervalSince1970
    // 9999-12-31T23:59:00Z
    guard interval >= 0, interval < 253_402_300_740, interval == interval.rounded(.down) else {
        return nil
    }
    let seconds = Int64(interval)
    let days = seconds / 86_400
    let second = seconds % 86_400

    // Civil date from days since 1970-01-01, per http://howardhinnant.github.io/date_algorithms.html#civil_from_days
    // Days are shifted to count from 0000-03-01, so that a leap day is the last day of its year.
    // The date range above keeps every value here non-negative.
    let dayNumber = days + 719_468
    let era = dayNumber / 146_097
    let dayOfEra = dayNumber - era * 146_097
    let yearOfEra = (dayOfEra - dayOfEra / 1460 + dayOfEra / 36524 - dayOfEra / 146_096) / 365
    let dayOfYear = dayOfEra - (365 * yearOfEra + yearOfEra / 4 - yearOfEra / 100)
    let shiftedMonth = (5 * dayOfYear + 2) / 153
    let day = dayOfYear - (153 * shiftedMonth + 2) / 5 + 1
    let month = shiftedMonth < 10 ? shiftedMonth + 3 : shiftedMonth - 9
    let year = yearOfEra + era * 400 + (month <= 2 ? 1 : 0)
    // 1970-01-01 was a Thursday.
    let weekday = Int((days + 4) % 7)

    var bytes = [UInt8]()
    bytes.reserveCapacity(29)
    func appendDigits(_ value: Int64, count: Int) {
        var divisor: Int64 = 1
        for _ in 1..<count { divisor *= 10 }
        while divisor > 0 {
            bytes.append(UInt8(ascii: "0") + UInt8(value / divisor % 10))
            divisor /= 10
        }
    }
    bytes.append(contentsOf: imfDayNames[weekday])
    bytes.append(contentsOf: ", ".utf8)
    appendDigits(day, count: 2)
    bytes.append(UInt8(ascii: " "))
    bytes.append(contentsOf: imfMonthNames[Int(month) - 1])
    bytes.append(UInt8(ascii: " "))
    appendDigits(year, count: 4)
    bytes.append(UInt8(ascii: " "))
    appendDigits(second / 3600, count: 2)
    bytes.append(UInt8(ascii: ":"))
    appendDigits(second / 60 % 60, count: 2)
    bytes.append(UInt8(ascii: ":"))
    appendDigits(second % 60, count: 2)
    bytes.append(contentsOf: " GMT".utf8)
    // swiftlint:disable:next optional_data_string_conversion
    return String(decoding: bytes, as: UTF8.self)
}
