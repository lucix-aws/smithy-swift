//
// Copyright Amazon.com Inc. or its affiliates.
// All Rights Reserved.
//
// SPDX-License-Identifier: Apache-2.0
//

import struct Foundation.Data
@_spi(SchemaBasedSerde)
import HTTPBindingsTestSDK
@_spi(SchemaBasedSerde)
import Smithy
@_spi(SchemaBasedSerde)
import SmithyHTTPAPI
@_spi(SchemaBasedSerde)
import SmithySerialization
import XCTest

final class HTTPBindingsSerializerBodyTests: XCTestCase {

    // Fails the test if a body serializer is made.
    private struct NoBodyCodec: Codec {
        struct MadeSerializer: Error {}

        func makeSerializer() throws -> any ShapeSerializer {
            throw MadeSerializer()
        }

        func makeDeserializer(data: Data) throws -> any ShapeDeserializer {
            throw MadeSerializer()
        }
    }

    func test_noBodyBoundMembers_noBodySerializerIsMade() throws {
        let operation = HTTPBindingsClient.allBoundMembersOperation
        let input = AllBoundMembersInput(a: "xyz", b: 321, c: true)

        let subject = try HTTPBindingsSerializer(codec: NoBodyCodec(), operation: operation)
        try input.serialize(subject)

        XCTAssertNil(try subject.data)
        XCTAssertNil(subject.mediaType)
        XCTAssertFalse(subject.headers.exists(name: "Content-Type"))
        guard case .noStream = try subject.body else { return XCTFail("expected no body") }
    }

    func test_bodyBoundMembers_bodySerializerIsMade() throws {
        let operation = HTTPBindingsClient.allUnboundMembersOperation

        XCTAssertThrowsError(try HTTPBindingsSerializer(codec: NoBodyCodec(), operation: operation)) { error in
            XCTAssertTrue(error is NoBodyCodec.MadeSerializer)
        }
    }
}
