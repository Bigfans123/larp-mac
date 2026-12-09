import AppKit
import Foundation

// Derived from virtual-67/Virtual (LGPL-2.1-or-later, Copyright © 2026 Daniel Özdek):
// - app/Sources/Virtual/WindowsIcon.swift (PEResources / RT_GROUP_ICON / RT_ICON)
// - app/Sources/Virtual/ExecutableRequirements.swift (PE header & import table parser)

/// Summary of an inspected Windows Portable Executable (`.exe`).
public struct PEInspectionResult: Equatable, Sendable {
    public let isValidPE: Bool
    public let architecture: String
    public let is64Bit: Bool
    public let fileSizeBytes: UInt64
    public let importsCount: Int
    public let sampleImports: [String]
}

/// Inspects Windows `.exe` binaries (PE headers, x64 verification, and embedded icon extraction).
public enum WindowsPEInspector {
    private static var iconCache: [String: NSImage] = [:]

    /// Inspects a Windows `.exe` file without executing it.
    public static func inspect(url: URL) -> PEInspectionResult {
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map { UInt64(max(0, $0)) } ?? 0
        guard let data = try? Data(contentsOf: url, options: .mappedIfSafe) else {
            return PEInspectionResult(isValidPE: false, architecture: "unknown", is64Bit: false, fileSizeBytes: size, importsCount: 0, sampleImports: [])
        }
        let header = PEImports(data: data)
        guard header.valid else {
            return PEInspectionResult(isValidPE: false, architecture: "invalid", is64Bit: false, fileSizeBytes: size, importsCount: 0, sampleImports: [])
        }
        let arch: String
        let is64: Bool
        switch header.machine {
        case 0x8664: arch = "x86_64 (AMD64)"; is64 = true
        case 0x014c: arch = "x86 (32-bit)"; is64 = false
        case 0xAA64: arch = "ARM64"; is64 = true
        default: arch = String(format: "0x%04X", header.machine); is64 = header.isPE32Plus
        }
        let imports = header.names
        return PEInspectionResult(
            isValidPE: true,
            architecture: arch,
            is64Bit: is64,
            fileSizeBytes: size,
            importsCount: imports.count,
            sampleImports: Array(imports.prefix(8))
        )
    }

    /// Extracts the highest-resolution icon from a Windows `.exe` PE resource table (`RT_GROUP_ICON` / `RT_ICON`).
    public static func icon(forExecutableURL url: URL) -> NSImage? {
        if let cached = iconCache[url.path] { return cached }
        guard let img = extractFromExecutable(url) else { return nil }
        iconCache[url.path] = img
        return img
    }

    private static func extractFromExecutable(_ url: URL, index: Int = 0) -> NSImage? {
        guard let data = try? Data(contentsOf: url, options: .alwaysMapped),
              let pe = PEResources(data) else { return nil }
        guard let group = pe.groupIcon(index), group.count >= 6 else { return nil }
        let count = Int(group.peU16(4))
        var best: (id: Int, size: Int, bits: Int)?
        for i in 0..<count where 6 + i * 14 + 14 <= group.count {
            let entry = 6 + i * 14
            let width = Int(group[group.startIndex + entry]) == 0 ? 256 : Int(group[group.startIndex + entry])
            let bits = Int(group.peU16(entry + 6))
            let id = Int(group.peU16(entry + 12))
            if best == nil || width > best!.size || (width == best!.size && bits > best!.bits) {
                best = (id, width, bits)
            }
        }
        guard let choice = best, let bitmap = pe.resource(type: 3, id: choice.id) else { return nil }
        if bitmap.starts(with: [0x89, 0x50, 0x4E, 0x47]) {
            return NSImage(data: bitmap)
        }
        // Wrap single DIB payload into an ICO container readable by NSImage.
        var ico = Data([0, 0, 1, 0, 1, 0])
        let size = choice.size >= 256 ? 0 : UInt8(choice.size)
        ico.append(contentsOf: [size, size, 0, 0, 1, 0])
        ico.append(contentsOf: withUnsafeBytes(of: UInt16(choice.bits).littleEndian, Array.init))
        ico.append(contentsOf: withUnsafeBytes(of: UInt32(bitmap.count).littleEndian, Array.init))
        ico.append(contentsOf: withUnsafeBytes(of: UInt32(22).littleEndian, Array.init))
        ico.append(bitmap)
        return NSImage(data: ico)
    }

    // MARK: - PE Import Table Reader (adapted from virtual-67/Virtual)

    private struct PEImports {
        let data: Data
        private func word(_ offset: Int) -> UInt16 {
            guard offset >= 0, offset + 2 <= data.count else { return 0 }
            return UInt16(data[offset]) | UInt16(data[offset + 1]) << 8
        }
        private func dword(_ offset: Int) -> UInt32 {
            UInt32(word(offset)) | UInt32(word(offset + 2)) << 16
        }
        private var pe: Int { Int(dword(0x3c)) }
        var valid: Bool {
            data.count >= 64 && word(0) == 0x5a4d && pe >= 0 && pe <= data.count - 24 && dword(pe) == 0x4550
        }
        var machine: UInt16 { valid ? word(pe + 4) : 0 }
        var isPE32Plus: Bool { valid && pe + 26 <= data.count && word(pe + 24) == 0x20b }
        private var directory: Int { pe + 24 + (isPE32Plus ? 112 : 96) }

        private func offset(_ rva: UInt32) -> Int? {
            let sections = pe + 24 + Int(word(pe + 20))
            for index in 0..<min(Int(word(pe + 6)), 96) {
                let section = sections + index * 40
                guard section + 40 <= data.count else { return nil }
                let base = dword(section + 12)
                let length = max(dword(section + 8), dword(section + 16))
                if rva >= base && UInt64(rva) < UInt64(base) + UInt64(length) {
                    let file = UInt64(dword(section + 20)) + UInt64(rva - base)
                    return file < UInt64(data.count) ? Int(file) : nil
                }
            }
            return nil
        }

        var names: [String] {
            guard valid, directory + 12 <= data.count, let table = offset(dword(directory + 8)) else { return [] }
            var result: [String] = []
            for index in 0..<4096 {
                let descriptor = table + index * 20
                guard descriptor + 20 <= data.count, dword(descriptor + 12) != 0 else { break }
                guard let start = offset(dword(descriptor + 12)) else { continue }
                let end = min(data.count, start + 256)
                if let zero = data[start..<end].firstIndex(of: 0),
                   let name = String(data: data[start..<zero], encoding: .ascii) {
                    result.append(name.lowercased())
                }
            }
            return result
        }
    }

    // MARK: - PE Resource Tree Reader (adapted from virtual-67/Virtual)

    private struct PEResources {
        let data: Data
        let rootOffset: Int
        let sections: [(rva: Int, size: Int, offset: Int)]

        init?(_ data: Data) {
            self.data = data
            guard data.count > 0x40, data.peU16(0) == 0x5A4D else { return nil }
            let pe = Int(data.peU32(0x3C))
            guard pe >= 0, pe + 24 < data.count, data.peU32(pe) == 0x4550 else { return nil }
            let sectionCount = Int(data.peU16(pe + 6))
            let optionalSize = Int(data.peU16(pe + 20))
            let optional = pe + 24
            let magic = data.peU16(optional)
            let directories = optional + (magic == 0x20B ? 112 : 96)
            guard directories + 24 <= data.count else { return nil }
            let resourceRVA = Int(data.peU32(directories + 16))
            guard resourceRVA != 0 else { return nil }
            var list: [(Int, Int, Int)] = []
            let table = optional + optionalSize
            for i in 0..<min(sectionCount, 96) {
                let s = table + i * 40
                guard s + 40 <= data.count else { break }
                list.append((Int(data.peU32(s + 12)), max(Int(data.peU32(s + 8)), Int(data.peU32(s + 16))), Int(data.peU32(s + 20))))
            }
            sections = list
            guard let root = PEResources.offset(of: resourceRVA, in: list) else { return nil }
            rootOffset = root
        }

        private static func offset(of rva: Int, in sections: [(rva: Int, size: Int, offset: Int)]) -> Int? {
            for s in sections where rva >= s.rva && rva < s.rva + s.size {
                return rva - s.rva + s.offset
            }
            return nil
        }

        private func entries(at directory: Int) -> [(id: Int, target: Int, isDirectory: Bool)] {
            guard directory >= 0, directory + 16 <= data.count else { return [] }
            let count = Int(data.peU16(directory + 12)) + Int(data.peU16(directory + 14))
            return (0..<min(count, 1024)).compactMap { i in
                let e = directory + 16 + i * 8
                guard e + 8 <= data.count else { return nil }
                let target = data.peU32(e + 4)
                return (Int(data.peU32(e)), rootOffset + Int(target & 0x7FFF_FFFF), target & 0x8000_0000 != 0)
            }
        }

        private func leaf(_ directory: Int) -> Data? {
            var node = directory
            for _ in 0..<2 {
                guard let first = entries(at: node).first else { return nil }
                if !first.isDirectory {
                    guard first.target >= 0, first.target + 8 <= data.count,
                          let start = PEResources.offset(of: Int(data.peU32(first.target)), in: sections) else { return nil }
                    let size = Int(data.peU32(first.target + 4))
                    guard start >= 0, size > 0, start + size <= data.count else { return nil }
                    return data.subdata(in: start..<(start + size))
                }
                node = first.target
            }
            return nil
        }

        func groupIcon(_ index: Int) -> Data? {
            guard let typeDir = entries(at: rootOffset).first(where: { $0.id == 14 && $0.isDirectory }) else { return nil }
            let groups = entries(at: typeDir.target).filter(\.isDirectory)
            let chosen = index < 0 ? groups.first { $0.id == -index } : (groups.indices.contains(index) ? groups[index] : nil)
            return (chosen ?? groups.first).flatMap { leaf($0.target) }
        }

        func resource(type: Int, id: Int) -> Data? {
            guard let typeDir = entries(at: rootOffset).first(where: { $0.id == type && $0.isDirectory }),
                  let entry = entries(at: typeDir.target).first(where: { $0.id == id && $0.isDirectory }) else { return nil }
            return leaf(entry.target)
        }
    }
}

private extension Data {
    func peU16(_ offset: Int) -> UInt16 {
        guard offset >= 0, offset + 2 <= count else { return 0 }
        return UInt16(self[startIndex + offset]) | UInt16(self[startIndex + offset + 1]) << 8
    }

    func peU32(_ offset: Int) -> UInt32 {
        UInt32(peU16(offset)) | UInt32(peU16(offset + 2)) << 16
    }
}
