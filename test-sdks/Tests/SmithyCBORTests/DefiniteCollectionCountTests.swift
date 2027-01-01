//
// Copyright Amazon.com Inc. or its affiliates.
// All Rights Reserved.
//
// SPDX-License-Identifier: Apache-2.0
//

import AwsCommonRuntimeKit
@_spi(SchemaBasedSerde) import NullToleranceTestSDK
@_spi(SchemaBasedSerde) import Smithy
@_spi(SchemaBasedSerde) import SmithyCBOR
import XCTest

/// Tests that definite-length collections decode at any size, and that the element count
/// in the response is not trusted for allocation.
final class DefiniteCollectionCountTests: XCTestCase {

    func test_map_readsDefiniteMapLargerThanReservedCapacity() throws {
        let count = 1_000
        let cborEncoder = try CBOREncoder()
        cborEncoder.encode(.map_start(1))
        cborEncoder.encode(.text("map"))
        cborEncoder.encode(.map_start(count))
        var expected = [String: Int]()
        for index in 0..<count {
            cborEncoder.encode(.text("key\(index)"))
            cborEncoder.encode(.uint(UInt64(index)))
            expected["key\(index)"] = index
        }

        let subject = try SmithyCBOR.Deserializer(data: Data(cborEncoder.getEncoded()))
        let output = try NullToleranceTestOutput.deserialize(subject)

        XCTAssertEqual(output.map, expected)
    }

    func test_map_readsSmallDefiniteMap() throws {
        let cborEncoder = try CBOREncoder()
        cborEncoder.encode(.map_start(1))
        cborEncoder.encode(.text("map"))
        cborEncoder.encode(.map_start(3))
        for (key, value) in [("a", 1), ("b", 2), ("c", 3)] {
            cborEncoder.encode(.text(key))
            cborEncoder.encode(.uint(UInt64(value)))
        }

        let subject = try SmithyCBOR.Deserializer(data: Data(cborEncoder.getEncoded()))
        let output = try NullToleranceTestOutput.deserialize(subject)

        XCTAssertEqual(output.map, ["a": 1, "b": 2, "c": 3])
    }

    func test_map_throwsWhenDefiniteMapClaimsMoreEntriesThanItHas() throws {
        let cborEncoder = try CBOREncoder()
        cborEncoder.encode(.map_start(1))
        cborEncoder.encode(.text("map"))
        cborEncoder.encode(.map_start(Int(Int32.max)))
        cborEncoder.encode(.text("a"))
        cborEncoder.encode(.uint(1))

        let subject = try SmithyCBOR.Deserializer(data: Data(cborEncoder.getEncoded()))

        XCTAssertThrowsError(try NullToleranceTestOutput.deserialize(subject))
    }

    func test_list_readsDefiniteListLargerThanReservedCapacity() throws {
        let count = 1_000
        let cborEncoder = try CBOREncoder()
        cborEncoder.encode(.map_start(1))
        cborEncoder.encode(.text("list"))
        cborEncoder.encode(.array_start(count))
        for index in 0..<count {
            cborEncoder.encode(.uint(UInt64(index)))
        }

        let subject = try SmithyCBOR.Deserializer(data: Data(cborEncoder.getEncoded()))
        let output = try NullToleranceTestOutput.deserialize(subject)

        XCTAssertEqual(output.list, Array(0..<count))
    }

    func test_list_readsSmallDefiniteList() throws {
        let cborEncoder = try CBOREncoder()
        cborEncoder.encode(.map_start(1))
        cborEncoder.encode(.text("list"))
        cborEncoder.encode(.array_start(3))
        for value in [7, 8, 9] {
            cborEncoder.encode(.uint(UInt64(value)))
        }

        let subject = try SmithyCBOR.Deserializer(data: Data(cborEncoder.getEncoded()))
        let output = try NullToleranceTestOutput.deserialize(subject)

        XCTAssertEqual(output.list, [7, 8, 9])
    }

    func test_list_throwsWhenDefiniteListClaimsMoreElementsThanItHas() throws {
        let cborEncoder = try CBOREncoder()
        cborEncoder.encode(.map_start(1))
        cborEncoder.encode(.text("list"))
        cborEncoder.encode(.array_start(Int(Int32.max)))
        cborEncoder.encode(.uint(1))

        let subject = try SmithyCBOR.Deserializer(data: Data(cborEncoder.getEncoded()))

        XCTAssertThrowsError(try NullToleranceTestOutput.deserialize(subject))
    }
}
