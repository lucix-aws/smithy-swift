//
// Copyright Amazon.com Inc. or its affiliates.
// All Rights Reserved.
//
// SPDX-License-Identifier: Apache-2.0
//

import Foundation
@_spi(SchemaBasedSerde) import Smithy
@_spi(SchemaBasedSerde) import SmithyXML
import XCTest

final class DeserializerFloatingPointTests: XCTestCase {

    func test_readDouble_itReadsDecimalNumbers() throws {
        let cases: [(String, Double)] = [
            ("75", 75), ("72.5", 72.5), ("-2.25", -2.25), ("+.5", 0.5), (".5", 0.5),
            ("1e3", 1000), ("1E-3", 0.001), (" 7 ", 7), ("0", 0),
        ]
        for (text, expected) in cases {
            XCTAssertEqual(try readDouble(text), expected, text)
        }
    }

    func test_readDouble_itRejectsHexNumbersInEitherCase() {
        for text in ["0x1p3", "0X1P3", "-0x10", "+0Xa", "1x", "x1"] {
            XCTAssertThrowsError(try readDouble(text), text)
        }
    }

    func test_readFloat_itRejectsHexNumbersInEitherCase() throws {
        XCTAssertEqual(try readFloat("1.5"), 1.5)
        XCTAssertThrowsError(try readFloat("0x1p3"))
        XCTAssertThrowsError(try readFloat("0X1P3"))
    }

    private func readDouble(_ text: String) throws -> Double {
        try Deserializer(data: Data("<v>\(text)</v>".utf8)).readDouble(Prelude.doubleSchema)
    }

    private func readFloat(_ text: String) throws -> Float {
        try Deserializer(data: Data("<v>\(text)</v>".utf8)).readFloat(Prelude.floatSchema)
    }
}
