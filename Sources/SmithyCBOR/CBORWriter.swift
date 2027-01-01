//
// Copyright Amazon.com Inc. or its affiliates.
// All Rights Reserved.
//
// SPDX-License-Identifier: Apache-2.0
//

import struct Foundation.Data

/// Writes CBOR into a byte array, producing the same bytes as `AwsCommonRuntimeKit.CBOREncoder`.
struct CBORWriter {
    private(set) var bytes: [UInt8] = []

    mutating func writeUInt(_ value: UInt64) {
        writeHead(major: 0, value)
    }

    mutating func writeInt(_ value: Int64) {
        if value >= 0 {
            writeHead(major: 0, UInt64(value))
        } else {
            writeHead(major: 1, UInt64(-1 - value))
        }
    }

    mutating func writeText(_ value: String) {
        let utf8 = value.utf8
        writeHead(major: 3, UInt64(utf8.count))
        if utf8.withContiguousStorageIfAvailable({ bytes.append(contentsOf: $0) }) == nil {
            bytes.append(contentsOf: utf8)
        }
    }

    mutating func writeBytes(_ value: Data) {
        writeHead(major: 2, UInt64(value.count))
        value.withUnsafeBytes { bytes.append(contentsOf: $0) }
    }

    mutating func writeArrayStart(_ count: Int) {
        writeHead(major: 4, UInt64(count))
    }

    mutating func writeMapStart(_ count: Int) {
        writeHead(major: 5, UInt64(count))
    }

    mutating func writeTag(_ tag: UInt64) {
        writeHead(major: 6, tag)
    }

    mutating func writeIndefiniteMapStart() {
        bytes.append(0xBF)
    }

    mutating func writeBreak() {
        bytes.append(0xFF)
    }

    mutating func writeBool(_ value: Bool) {
        bytes.append(value ? 0xF5 : 0xF4)
    }

    mutating func writeNull() {
        bytes.append(0xF6)
    }

    mutating func writeRaw(_ encoded: [UInt8]) {
        bytes.append(contentsOf: encoded)
    }

    /// Writes the smallest lossless form: an integer if the value is integral and fits in 32 bits,
    /// else a single-precision float, else a double. Non-finite values are written as single floats.
    mutating func writeDouble(_ value: Double) {
        guard value.isFinite else {
            writeSingle(Float(value))
            return
        }
        if value <= Double(UInt32.max) && value >= -(Double(UInt32.max) + 1) {
            let intValue = Int64(value)
            if value == Double(intValue) {
                writeInt(intValue)
                return
            }
        }
        if value <= Double(Float.greatestFiniteMagnitude) && value >= -Double(Float.greatestFiniteMagnitude) {
            let floatValue = Float(value)
            if value == Double(floatValue) {
                writeSingle(floatValue)
                return
            }
        }
        bytes.append(0xFB)
        writeBigEndian(value.bitPattern, byteCount: 8)
    }

    private mutating func writeSingle(_ value: Float) {
        bytes.append(0xFA)
        writeBigEndian(UInt64(value.isNaN ? 0x7FC0_0000 : value.bitPattern), byteCount: 4)
    }

    private mutating func writeHead(major: UInt8, _ value: UInt64) {
        let type = major << 5
        if value <= 23 {
            bytes.append(type | UInt8(value))
        } else if value <= UInt64(UInt8.max) {
            bytes.append(type | 24)
            bytes.append(UInt8(value))
        } else if value <= UInt64(UInt16.max) {
            bytes.append(type | 25)
            writeBigEndian(value, byteCount: 2)
        } else if value <= UInt64(UInt32.max) {
            bytes.append(type | 26)
            writeBigEndian(value, byteCount: 4)
        } else {
            bytes.append(type | 27)
            writeBigEndian(value, byteCount: 8)
        }
    }

    private mutating func writeBigEndian(_ value: UInt64, byteCount: Int) {
        var shift = (byteCount - 1) * 8
        while shift >= 0 {
            bytes.append(UInt8(truncatingIfNeeded: value >> UInt64(shift)))
            shift -= 8
        }
    }
}
