//
// Copyright Amazon.com Inc. or its affiliates.
// All Rights Reserved.
//
// SPDX-License-Identifier: Apache-2.0
//

import Foundation
@_spi(SchemaBasedSerde) @testable import SmithyJSON
import XCTest

final class JSONValueTests: XCTestCase {

    func test_init_readsEveryKindOfValueInNestedContainers() throws {
        let json = #"{"a":[{"s":"x","n":1.5,"b":true,"z":null},[],{}],"e":"y"}"#
        let jsonObject = try JSONSerialization.jsonObject(with: Data(json.utf8), options: .fragmentsAllowed)
        let value = try JSONValue(from: jsonObject)
        let expected = JSONValue.object([
            "a": .list([
                .object(["s": .string("x"), "n": .number(NSNumber(value: 1.5)), "b": .bool(true), "z": .null]),
                .list([]),
                .object([:]),
            ]),
            "e": .string("y"),
        ])
        XCTAssertEqual(value, expected)
    }
}
