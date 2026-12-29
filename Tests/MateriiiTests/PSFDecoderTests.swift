import Foundation
@testable import MusicPlayer
import XCTest

final class PSFDecoderTests: XCTestCase {
    private static let psxExeSignature = "PS-X EXE"
    private static let psxExeHeaderSize = 2048
    private static let loadAddress: UInt32 = 0x8001_0000
    private static let stackPointer: UInt32 = 0x801F_FFF0
    private static let syntheticTitle = "DisableEvent Zero"
    private static let renderSampleCount = 2048
    private static let maxStoredBlockSize = 65535
    private static let zlibHeader: [UInt8] = [0x78, 0x01]
    private static let mipsCode: [UInt32] = [
        // addiu r8, r0, 6000
        0x2408_1770,
        // loop: addiu r8, r8, -1
        0x2508_FFFF,
        // bne r8, r0, loop
        0x1500_FFFE,
        // nop
        0x0000_0000,
        // addiu a0, r0, 0
        0x2404_0000,
        // addiu r9, r0, 0x0d (DisableEvent)
        0x2409_000D,
        // lui r31, 0x8001
        0x3C1F_8001,
        // ori r31, r31, 0x002C
        0x37FF_002C,
        // addiu r10, r0, 0xb0 (BIOS B0 vector)
        0x240A_00B0,
        // jr r10
        0x0140_0008,
        // nop
        0x0000_0000,
        // returnLoop: beq r0, r0, returnLoop
        0x1000_FFFF,
        // nop
        0x0000_0000,
    ]

    func testDisableEventWithZeroHandleDoesNotCrashDecoder() throws {
        let psfURL = try Self.makeSyntheticPSFFile()
        defer { try? FileManager.default.removeItem(at: psfURL) }

        let decoder = try OpenPsfDecoder(path: psfURL)
        XCTAssertEqual(decoder.metadata.title, Self.syntheticTitle)

        var samples = [Int16](repeating: 0, count: Self.renderSampleCount)
        try samples.withUnsafeMutableBufferPointer { buffer in
            guard let baseAddress = buffer.baseAddress else {
                XCTFail("Missing sample buffer base address")
                return
            }
            try decoder.render(into: baseAddress, sampleCount: Int32(buffer.count))
        }

        XCTAssertGreaterThan(decoder.currentPlaybackDuration(), .zero)
    }

    private static func makeSyntheticPSFFile() throws -> URL {
        let section = makePSXExecutable()
        let compressedSection = zlibStoredStream(section)

        var psf = Data(repeating: 0, count: 16)
        psf.replaceSubrange(0 ..< 4, with: [0x50, 0x53, 0x46, 0x01])
        writeUInt32LE(UInt32(compressedSection.count), to: &psf, at: 8)
        writeUInt32LE(crc32(compressedSection), to: &psf, at: 12)
        psf.append(compressedSection)
        psf.append(Data("[TAG]title=\(Self.syntheticTitle)\n".utf8))

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("synthetic-disable-event-zero-\(UUID().uuidString)")
            .appendingPathExtension("psf")
        try psf.write(to: url)
        return url
    }

    private static func makePSXExecutable() -> Data {
        var exe = Data(repeating: 0, count: Self.psxExeHeaderSize)
        exe.replaceSubrange(0 ..< Self.psxExeSignature.utf8.count, with: Data(Self.psxExeSignature.utf8))
        writeUInt32LE(Self.loadAddress, to: &exe, at: 0x10)
        writeUInt32LE(0, to: &exe, at: 0x14)
        writeUInt32LE(Self.loadAddress, to: &exe, at: 0x18)
        writeUInt32LE(UInt32(Self.mipsCode.count * MemoryLayout<UInt32>.size), to: &exe, at: 0x1C)
        writeUInt32LE(Self.stackPointer, to: &exe, at: 0x30)

        for instruction in Self.mipsCode {
            appendUInt32LE(instruction, to: &exe)
        }
        return exe
    }

    private static func zlibStoredStream(_ input: Data) -> Data {
        var stream = Data(Self.zlibHeader)
        var remaining = input
        while !remaining.isEmpty {
            let chunkSize = min(remaining.count, Self.maxStoredBlockSize)
            let chunk = remaining.prefix(chunkSize)
            remaining = remaining.dropFirst(chunkSize)
            stream.append(remaining.isEmpty ? 0x01 : 0x00)
            let length = UInt16(chunkSize)
            appendUInt16LE(length, to: &stream)
            appendUInt16LE(~length, to: &stream)
            stream.append(chunk)
        }
        appendUInt32BE(adler32(input), to: &stream)
        return stream
    }

    private static func crc32(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFF_FFFF
        for byte in data {
            crc ^= UInt32(byte)
            for _ in 0 ..< 8 {
                crc = (crc >> 1) ^ ((crc & 1) == 0 ? 0 : 0xEDB8_8320)
            }
        }
        return crc ^ 0xFFFF_FFFF
    }

    private static func adler32(_ data: Data) -> UInt32 {
        let modulus: UInt32 = 65521
        var first: UInt32 = 1
        var second: UInt32 = 0
        for byte in data {
            first = (first + UInt32(byte)) % modulus
            second = (second + first) % modulus
        }
        return (second << 16) | first
    }

    private static func writeUInt32LE(_ value: UInt32, to data: inout Data, at offset: Int) {
        data[offset] = UInt8(truncatingIfNeeded: value)
        data[offset + 1] = UInt8(truncatingIfNeeded: value >> 8)
        data[offset + 2] = UInt8(truncatingIfNeeded: value >> 16)
        data[offset + 3] = UInt8(truncatingIfNeeded: value >> 24)
    }

    private static func appendUInt32LE(_ value: UInt32, to data: inout Data) {
        data.append(UInt8(truncatingIfNeeded: value))
        data.append(UInt8(truncatingIfNeeded: value >> 8))
        data.append(UInt8(truncatingIfNeeded: value >> 16))
        data.append(UInt8(truncatingIfNeeded: value >> 24))
    }

    private static func appendUInt16LE(_ value: UInt16, to data: inout Data) {
        data.append(UInt8(truncatingIfNeeded: value))
        data.append(UInt8(truncatingIfNeeded: value >> 8))
    }

    private static func appendUInt32BE(_ value: UInt32, to data: inout Data) {
        data.append(UInt8(truncatingIfNeeded: value >> 24))
        data.append(UInt8(truncatingIfNeeded: value >> 16))
        data.append(UInt8(truncatingIfNeeded: value >> 8))
        data.append(UInt8(truncatingIfNeeded: value))
    }
}
