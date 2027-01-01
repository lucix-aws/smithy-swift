//
// Copyright Amazon.com Inc. or its affiliates.
// All Rights Reserved.
//
// SPDX-License-Identifier: Apache-2.0
//

import class AwsCommonRuntimeKit.CBOREncoder
import struct Foundation.Data
import struct Foundation.Date
import struct Smithy.BigDecimal
import struct Smithy.BigInteger
@_spi(SchemaBasedSerde)
import class Smithy.Schema
import protocol Smithy.SmithyDocument
@_spi(SchemaBasedSerde)
import protocol SmithySerialization.SerializableStruct
import struct SmithySerialization.SerializerError
@_spi(SchemaBasedSerde)
import protocol SmithySerialization.ShapeSerializer
@_spi(SchemaBasedSerde)
import typealias SmithySerialization.WriteValueConsumer

@_spi(SchemaBasedSerde)
public final class Serializer: ShapeSerializer {
    private var writer = CBORWriter()

    public init() throws {}

    // MARK: - ShapeSerializer conformance

    public func writeStruct<S: SerializableStruct>(_ schema: Schema, _ value: S) throws {
        writeMember(schema: schema)
        writer.writeIndefiniteMapStart()
        try value.serializeMembers(schema, self)
        writer.writeBreak()
    }

    public func writeList<E>(_ schema: Schema, _ value: [E], _ consumer: WriteValueConsumer<E>) throws {
        writeMember(schema: schema)
        writer.writeArrayStart(value.count)
        for element in value {
            try consumer(element, self)
        }
    }

    public func writeMap<V>(_ schema: Schema, _ value: [String: V], _ consumer: WriteValueConsumer<V>) throws {
        writeMember(schema: schema)
        writer.writeMapStart(value.count)
        for (key, value) in value {
            writer.writeText(key)
            try consumer(value, self)
        }
    }

    public func writeBoolean(_ schema: Schema, _ value: Bool) throws {
        writeMember(schema: schema)
        writer.writeBool(value)
    }

    public func writeByte(_ schema: Schema, _ value: Int8) throws {
        writeMember(schema: schema)
        writer.writeInt(Int64(value))
    }

    public func writeShort(_ schema: Schema, _ value: Int16) throws {
        writeMember(schema: schema)
        writer.writeInt(Int64(value))
    }

    public func writeInteger(_ schema: Schema, _ value: Int32) throws {
        writeMember(schema: schema)
        writer.writeInt(Int64(value))
    }

    public func writeLong(_ schema: Schema, _ value: Int64) throws {
        writeMember(schema: schema)
        writer.writeInt(value)
    }

    public func writeFloat(_ schema: Schema, _ value: Float) throws {
        writeMember(schema: schema)
        writer.writeDouble(Double(value))
    }

    public func writeDouble(_ schema: Schema, _ value: Double) throws {
        writeMember(schema: schema)
        writer.writeDouble(value)
    }

    public func writeBigInteger(_ schema: Schema, _ value: BigInteger) throws {
        let crtValue = try value.crt()
        let encoder = try CBOREncoder()
        encoder.encode(.bigInteger(crtValue))
        writeMember(schema: schema)
        writer.writeRaw(encoder.getEncoded())
    }

    public func writeBigDecimal(_ schema: Schema, _ value: BigDecimal) throws {
        let crtValue = try value.crt()
        let encoder = try CBOREncoder()
        encoder.encode(.bigDecimal(crtValue))
        writeMember(schema: schema)
        writer.writeRaw(encoder.getEncoded())
    }

    public func writeString(_ schema: Schema, _ value: String) throws {
        writeMember(schema: schema)
        writer.writeText(value)
    }

    public func writeBlob(_ schema: Schema, _ value: Data) throws {
        writeMember(schema: schema)
        writer.writeBytes(value)
    }

    public func writeTimestamp(_ schema: Schema, _ value: Date) throws {
        writeMember(schema: schema)
        writer.writeTag(1)
        writer.writeDouble(value.timeIntervalSince1970)
    }

    public func writeNull(_ schema: Schema) throws {
        writeMember(schema: schema)
        writer.writeNull()
    }

    public func writeDocument(_ schema: Schema, _ value: any SmithyDocument) throws {
        throw SerializerError("Document type not implemented in CBOR")
    }

    public var data: Data? {
        writer.bytes.isEmpty ? nil : Data(writer.bytes)
    }

    public var mediaType: String? { "application/cbor" }

    // MARK: - Private methods

    private func writeMember(schema: Schema) {
        guard let memberName = schema.memberName else { return }
        writer.writeText(memberName)
    }
}
