//
// Copyright Amazon.com Inc. or its affiliates.
// All Rights Reserved.
//
// SPDX-License-Identifier: Apache-2.0
//

@_spi(SchemaBasedSerde) import Smithy
@_spi(SchemaBasedSerde) import SmithyFormURL
@_spi(SchemaBasedSerde) import SmithySerialization
import XCTest

final class SerializerListIndexTests: XCTestCase {

    func test_elementsAreWrittenInOrderWithMultiDigitIndices() throws {
        let values = (1...12).map { "v\($0)" }
        let body = try serialize { schema, s in
            let member = schema.members[0]
            let elementSchema = member.target!.member
            try s.writeList(member, values) { try $1.writeString(elementSchema, $0) }
        }
        let expected = values.enumerated().map { "Items.member.\($0.offset + 1)=\($0.element)" }
        XCTAssertEqual(body, expected.joined(separator: "&"))
    }

    func test_nestedListsOfNonTrivialElements() throws {
        let values: [[Box]] = [[Box("a"), Box("b")], [], [Box("c")]]
        let body = try serialize { schema, s in
            let member = schema.members[1]
            let innerSchema = member.target!.member
            try s.writeList(member, values) { inner, s in
                try s.writeList(innerSchema, inner) { box, s in
                    try s.writeString(innerSchema.target!.member, box.value)
                }
            }
        }
        XCTAssertEqual(
            body,
            "Nested.member.1.member.1=a&Nested.member.1.member.2=b&Nested.member.2=&Nested.member.3.member.1=c"
        )
    }

    private func serialize(_ members: @escaping (Schema, any ShapeSerializer) throws -> Void) throws -> String {
        let subject = Serializer(variant: .awsQuery)
        try ListTestStruct(members: members).serialize(subject)
        return try XCTUnwrap(String(bytes: try subject.data ?? Data(), encoding: .utf8))
    }
}

private final class Box {
    let value: String
    init(_ value: String) { self.value = value }
}

private struct ListTestStruct: SerializableStruct {
    let members: (Schema, any ShapeSerializer) throws -> Void

    func serialize(_ serializer: any ShapeSerializer) throws {
        try serializer.writeStruct(listIndexInputSchema, self)
    }

    func serializeMembers(_ schema: Schema, _ serializer: any ShapeSerializer) throws {
        try members(schema, serializer)
    }
}

private let ns = "smithy.swift.formurl.listindex"

private func listSchema(_ name: String, _ element: Schema) -> Schema {
    Schema(
        id: ShapeID(ns, name),
        type: .list,
        members: [
            Schema(id: ShapeID(ns, name, "member"), type: element.type,
                   containerType: .list, target: element, index: 0),
        ]
    )
}

private let stringListSchema = listSchema("StringList", Prelude.stringSchema)
private let nestedListSchema = listSchema("NestedList", stringListSchema)

private let listIndexInputSchema = Schema(
    id: ShapeID(ns, "ListIndexInput"),
    type: .structure,
    members: [
        Schema(id: ShapeID(ns, "ListIndexInput", "Items"), type: .list,
               containerType: .structure, target: stringListSchema, index: 0),
        Schema(id: ShapeID(ns, "ListIndexInput", "Nested"), type: .list,
               containerType: .structure, target: nestedListSchema, index: 1),
    ]
)
