//
// Copyright Amazon.com Inc. or its affiliates.
// All Rights Reserved.
//
// SPDX-License-Identifier: Apache-2.0
//

import Foundation
@_spi(SchemaBasedSerde) import Smithy
@_spi(SchemaBasedSerde) @testable import SmithyCBOR
@_spi(SchemaBasedSerde) import SmithySerialization
import XCTest

final class CBORWriterBlobTests: XCTestCase {

    func test_writeBytes_copiesOnlyTheSlicedRangeOfData() {
        let backing = Data((0..<3_000).map { UInt8(truncatingIfNeeded: $0) })
        for range in [0..<0, 1..<2, 5..<20, 100..<2_900, 2_999..<3_000] {
            let slice = backing[range]
            var writer = CBORWriter()
            writer.writeBytes(slice)
            XCTAssertEqual(Array(writer.bytes.suffix(range.count)), Array(backing[range]), "\(range)")
            XCTAssertEqual(writer.bytes.count - range.count, range.count < 24 ? 1 : (range.count < 256 ? 2 : 3))
        }
    }

    func test_writeBlob_outputDoesNotChangeWhenTheSourceDataIsMutated() throws {
        var source = Data(repeating: 7, count: 64)
        let subject = try Serializer()
        try subject.writeBlob(Schema(id: .init("ns.test", "Blob"), type: .blob), source)
        source.resetBytes(in: 0..<64)
        let expected = Data([0x58, 64] + [UInt8](repeating: 7, count: 64))
        XCTAssertEqual(subject.data, expected)
    }
}
