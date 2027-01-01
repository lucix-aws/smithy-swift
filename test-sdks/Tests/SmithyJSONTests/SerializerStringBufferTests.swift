//
// Copyright Amazon.com Inc. or its affiliates.
// All Rights Reserved.
//
// SPDX-License-Identifier: Apache-2.0
//

@_spi(SchemaBasedSerde) import AWSJSONTestSDK
import Foundation
@_spi(SchemaBasedSerde)
import SmithyJSON
import XCTest

// writeString scans the string's UTF-8 through an UnsafeBufferPointer and copies the runs
// between escaped bytes from it.  These tests check that each run begins and ends exactly
// at the buffer's bounds and at escaped bytes, with no byte skipped, repeated or read
// beyond the end of the buffer.
final class SerializerStringBufferTests: XCTestCase {

    private func serialize(_ string: String) throws -> String? {
        let subject = SmithyJSON.Serializer(usesJSONNameTrait: false)
        try SerdeOperationInput(string: string).serialize(subject)
        return String(data: try subject.data ?? Data(), encoding: .utf8)
    }

    func test_writeString_escapesAtFirstAndLastByte() throws {
        XCTAssertEqual(try serialize("\"abc\\"), #"{"string":"\"abc\\"}"#)
    }

    func test_writeString_escapesOnlyByte() throws {
        XCTAssertEqual(try serialize("\n"), #"{"string":"\n"}"#)
    }

    func test_writeString_escapesConsecutiveBytes() throws {
        XCTAssertEqual(try serialize("a\"\"\\\\b"), #"{"string":"a\"\"\\\\b"}"#)
    }

    func test_writeString_copiesLargeStringWithEscapesVerbatim() throws {
        let chunk = String(repeating: "xé🐼", count: 100)
        let original = chunk + "\t" + chunk + "\"" + chunk
        let expected = #"{"string":""# + chunk + #"\t"# + chunk + #"\""# + chunk + #""}"#
        XCTAssertEqual(try serialize(original), expected)
    }

    func test_writeString_leavesCallerStringUnchanged() throws {
        let original = String(repeating: "value\"", count: 20)
        let copy = original
        _ = try serialize(original)
        XCTAssertEqual(original, copy)
    }

    #if canImport(ObjectiveC)
    func test_writeString_handlesBridgedNonContiguousString() throws {
        let bridged = NSString(string: "bridged \u{00E9}\"string\"\n") as String
        XCTAssertEqual(try serialize(bridged), #"{"string":"bridged é\"string\"\n"}"#)
    }
    #endif
}
