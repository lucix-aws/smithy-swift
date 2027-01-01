//
// Copyright Amazon.com Inc. or its affiliates.
// All Rights Reserved.
//
// SPDX-License-Identifier: Apache-2.0
//

import AwsCommonRuntimeKit
import Foundation
@_spi(SchemaBasedSerde) import Smithy
@_spi(SchemaBasedSerde) @testable import SmithyCBOR
@_spi(SchemaBasedSerde) import SmithySerialization
import XCTest

/// Checks that `CBORWriter` and `Serializer` write exactly the bytes that `AwsCommonRuntimeKit.CBOREncoder` writes.
final class CBORWriterEquivalenceTests: XCTestCase {

    private static let unsignedEdgeCases: [UInt64] = [
        0, 1, 23, 24, 25, 255, 256, 65_535, 65_536, UInt64(UInt32.max) - 1, UInt64(UInt32.max),
        UInt64(UInt32.max) + 1, UInt64(Int64.max), UInt64.max - 1, UInt64.max,
    ]

    func test_uint_matchesCRT() throws {
        for value in Self.unsignedEdgeCases {
            try assertMatch(.uint(value)) { $0.writeUInt(value) }
        }
    }

    func test_int_matchesCRT() throws {
        var values: [Int64] = [Int64.min, Int64.min + 1, Int64.max, Int64.max - 1]
        for magnitude in Self.unsignedEdgeCases where magnitude <= UInt64(Int64.max) {
            values.append(Int64(magnitude))
            values.append(-Int64(magnitude))
            values.append(-Int64(magnitude) - (magnitude < UInt64(Int64.max) ? 1 : 0))
        }
        for value in values {
            try assertMatch(.int(value)) { $0.writeInt(value) }
        }
    }

    func test_double_matchesCRT_forEdgeCases() throws {
        let uint32Max = Double(UInt32.max)
        let floatMax = Double(Float.greatestFiniteMagnitude)
        let values: [Double] = [
            0, -0.0, 1, -1, 0.5, -0.5, 1.5, 0.1, -0.1, 23, 24, 255.5, 1e10, -1e10, 1e300, -1e300,
            uint32Max, uint32Max + 1, uint32Max - 0.5, -uint32Max, -uint32Max - 1, -uint32Max - 2, -uint32Max - 1.5,
            floatMax, -floatMax, floatMax.nextUp, (-floatMax).nextDown, Double(Float.leastNonzeroMagnitude),
            Double(Float.leastNormalMagnitude), Double.leastNonzeroMagnitude, Double.leastNormalMagnitude,
            Double.greatestFiniteMagnitude, -Double.greatestFiniteMagnitude, Double(Int64.max), Double(Int64.min),
            .infinity, -.infinity, .nan, -.nan, .signalingNaN, Double(bitPattern: 0x7FF0_0000_0000_0001),
            Double(Float(0.1)), Double(Float(1.0).nextUp), 3.4028235677973366e38,
        ]
        for value in values {
            try assertMatch(.double(value)) { $0.writeDouble(value) }
        }
    }

    func test_double_matchesCRT_forRandomInputs() throws {
        var random = SystemRandomNumberGenerator()
        for _ in 0..<20_000 {
            let bits = Double(bitPattern: random.next())
            let small = Double(Int32.random(in: .min ... .max, using: &random)) / Double(1 << Int.random(in: 0...12))
            let single = Double(Float(bitPattern: UInt32.random(in: 0 ... .max, using: &random)))
            for value in [bits, small, single] {
                try assertMatch(.double(value)) { $0.writeDouble(value) }
            }
        }
    }

    func test_text_matchesCRT() throws {
        var values = ["", "a", "test-id", "héllo wörld", "😀 emoji", "nul\u{0}inside", "\u{10FFFF}"]
        for count in [23, 24, 255, 256, 65_535, 65_536] {
            values.append(String(repeating: "x", count: count))
        }
        for value in values {
            try assertMatch(.text(value)) { $0.writeText(value) }
        }
    }

    func test_text_matchesCRT_forNonContiguousStrings() throws {
        #if canImport(Darwin)
        let bridged = NSString(string: "bridged ünïcode string that is long enough to be non-native") as String
        XCTAssertNil(bridged.utf8.withContiguousStorageIfAvailable { _ in true })
        try assertMatch(.text(bridged)) { $0.writeText(bridged) }
        #endif
    }

    func test_bytes_matchesCRT() throws {
        for count in [0, 1, 23, 24, 255, 256, 65_536] {
            let value = Data((0..<count).map { UInt8(truncatingIfNeeded: $0 &* 31) })
            try assertMatch(.bytes(value)) { $0.writeBytes(value) }
            let slice = Data([9, 9] + value)[2...]
            try assertMatch(.bytes(slice)) { $0.writeBytes(slice) }
        }
    }

    func test_structureTokens_matchCRT() throws {
        for count in [0, 1, 23, 24, 255, 256, 70_000] {
            try assertMatch(.array_start(count)) { $0.writeArrayStart(count) }
            try assertMatch(.map_start(count)) { $0.writeMapStart(count) }
        }
        for tag in Self.unsignedEdgeCases {
            try assertMatch(.tag(tag)) { $0.writeTag(tag) }
        }
        try assertMatch(.indef_map_start) { $0.writeIndefiniteMapStart() }
        try assertMatch(.indef_break) { $0.writeBreak() }
        try assertMatch(.bool(true)) { $0.writeBool(true) }
        try assertMatch(.bool(false)) { $0.writeBool(false) }
        try assertMatch(.null) { $0.writeNull() }
    }

    func test_serializer_matchesCRT_forTimestampsAndFloats() throws {
        let dates = [0, 1, -1, 1.5, 1_700_000_000, 1_700_000_000.123, 1e12, -1e12, .nan].map {
            Date(timeIntervalSince1970: $0)
        }
        for date in dates {
            try assertSerializerMatches([.date(date)]) { try $0.writeTimestamp(Self.schema(.timestamp), date) }
        }
        for value in [Float(0.1), 1.5, -3, .infinity, .nan, .greatestFiniteMagnitude, .leastNonzeroMagnitude] {
            try assertSerializerMatches([.double(Double(value))]) { try $0.writeFloat(Self.schema(.float), value) }
        }
    }

    func test_serializer_matchesCRT_forMembersAndCollections() throws {
        let member = Schema(id: .init("ns.test", "Struct", "name"), type: .string, containerType: .structure)
        let listMember = Schema(id: .init("ns.test", "List", "member"), type: .string, containerType: .list)
        try assertSerializerMatches([.text("name"), .text("value"), .text("value")]) {
            try $0.writeString(member, "value")
            try $0.writeString(listMember, "value")
        }
        try assertSerializerMatches([.array_start(2), .int(-5), .int(7)]) {
            try $0.writeList(Self.schema(.list), [Int32(-5), 7]) { try $1.writeInteger(listMember, $0) }
        }
        try assertSerializerMatches([.map_start(1), .text("k"), .bool(true)]) {
            try $0.writeMap(Self.schema(.map), ["k": true]) { try $1.writeBoolean(listMember, $0) }
        }
        try assertSerializerMatches([.text("name"), .null, .text("name"), .bytes(Data([1, 2]))]) {
            try $0.writeNull(member)
            try $0.writeBlob(member, Data([1, 2]))
        }
    }

    func test_serializer_dataIsNilWhenNothingWasWritten() throws {
        XCTAssertNil(try Serializer().data)
    }

    func test_serializer_dataDoesNotChangeWhenMoreIsWritten() throws {
        let subject = try Serializer()
        try subject.writeString(Self.schema(.string), "first")
        let first = try XCTUnwrap(subject.data)
        try subject.writeString(Self.schema(.string), "second")
        XCTAssertEqual(first, Data([0x65] + Array("first".utf8)))
        XCTAssertEqual(subject.data, Data([0x65] + Array("first".utf8) + [0x66] + Array("second".utf8)))
    }

    // MARK: - Private methods

    private static func schema(_ type: ShapeType) -> Schema {
        Schema(id: .init("ns.test", "Shape"), type: type)
    }

    private func assertMatch(
        _ value: CBORType,
        file: StaticString = #filePath,
        line: UInt = #line,
        _ write: (inout CBORWriter) -> Void
    ) throws {
        let encoder = try CBOREncoder()
        encoder.encode(value)
        var writer = CBORWriter()
        write(&writer)
        XCTAssertEqual(writer.bytes, encoder.getEncoded(), "\(value)", file: file, line: line)
    }

    private func assertSerializerMatches(
        _ values: [CBORType],
        file: StaticString = #filePath,
        line: UInt = #line,
        _ write: (Serializer) throws -> Void
    ) throws {
        let encoder = try CBOREncoder()
        values.forEach { encoder.encode($0) }
        let subject = try Serializer()
        try write(subject)
        XCTAssertEqual(subject.data, Data(encoder.getEncoded()), "\(values)", file: file, line: line)
    }
}
