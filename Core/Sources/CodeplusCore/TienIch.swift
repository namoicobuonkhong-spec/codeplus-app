// Tiện ích dùng chung: biểu thức chính quy kiểu Java (trên NSRegularExpression/ICU),
// các phép kiểm tra kí tự giống java.lang.Character, Random giống java.util.Random.
import Foundation

public final class Re {
    public let r: NSRegularExpression

    public init(_ mau: String, _ tuyChon: NSRegularExpression.Options = []) {
        do {
            r = try NSRegularExpression(pattern: mau, options: tuyChon)
        } catch {
            fatalError("Biểu thức chính quy sai: \(mau) — \(error)")
        }
    }

    @inline(__always) static func toanBo(_ s: String) -> NSRange {
        NSRange(location: 0, length: (s as NSString).length)
    }

    public func cacKhop(_ s: String) -> [NSTextCheckingResult] {
        r.matches(in: s, options: [], range: Re.toanBo(s))
    }

    public func khopDau(_ s: String) -> NSTextCheckingResult? {
        r.firstMatch(in: s, options: [], range: Re.toanBo(s))
    }

    public func co(_ s: String) -> Bool { khopDau(s) != nil }

    /// Java String.matches: khớp trọn chuỗi.
    public func khopTron(_ s: String) -> Bool {
        Re.neo(r.pattern, r.options).khopDau(s) != nil
    }

    private static var boNhoNeo: [String: Re] = [:]
    private static let khoaNeo = NSLock()

    static func neo(_ mau: String, _ tc: NSRegularExpression.Options) -> Re {
        khoaNeo.lock()
        defer { khoaNeo.unlock() }
        let k = "\(tc.rawValue)|\(mau)"
        if let x = boNhoNeo[k] { return x }
        let x = Re("\\A(?:" + mau + ")\\z", tc)
        boNhoNeo[k] = x
        return x
    }

    /// Java replaceAll (mẫu thay dùng $1…).
    public func thayHet(_ s: String, _ mauThay: String) -> String {
        r.stringByReplacingMatches(in: s, options: [], range: Re.toanBo(s), withTemplate: mauThay)
    }

    /// Thay bằng chuỗi cố định (không hiểu $).
    public func thayChu(_ s: String, _ chu: String) -> String {
        thayHet(s, NSRegularExpression.escapedTemplate(for: chu))
    }

    /// Java replaceFirst.
    public func thayDau(_ s: String, _ mauThay: String) -> String {
        guard let m = khopDau(s) else { return s }
        let ns = s as NSString
        let thay = r.replacementString(for: m, in: s, offset: 0, template: mauThay)
        return ns.replacingCharacters(in: m.range, with: thay)
    }

    /// Thay bằng hàm (appendReplacement/appendTail).
    public func thay(_ s: String, _ ham: (Khop) -> String) -> String {
        let ns = s as NSString
        let ds = cacKhop(s)
        if ds.isEmpty { return s }
        var out = ""
        var vt = 0
        for m in ds {
            out += ns.substring(with: NSRange(location: vt, length: m.range.location - vt))
            out += ham(Khop(m, ns))
            vt = m.range.location + m.range.length
        }
        out += ns.substring(from: vt)
        return out
    }

    /// Java String.split(regex): bỏ các phần rỗng ở cuối; khớp rỗng ở đầu không sinh phần rỗng.
    public func tach(_ s: String) -> [String] {
        let ns = s as NSString
        var ra: [String] = []
        var vt = 0
        for m in cacKhop(s) {
            if m.range.length == 0 && m.range.location == 0 { continue }
            if m.range.length == 0 && m.range.location >= ns.length { continue }
            ra.append(ns.substring(with: NSRange(location: vt, length: m.range.location - vt)))
            vt = m.range.location + m.range.length
        }
        ra.append(ns.substring(from: vt))
        while let c = ra.last, c.isEmpty, ra.count > 1 { ra.removeLast() }
        if ra.count == 1 && ra[0].isEmpty && !s.isEmpty { return [] }
        return ra
    }
}

/// Một kết quả khớp, đọc nhóm như Matcher.group(i).
public struct Khop {
    let m: NSTextCheckingResult
    let ns: NSString

    init(_ m: NSTextCheckingResult, _ ns: NSString) {
        self.m = m
        self.ns = ns
    }

    public subscript(_ i: Int) -> String? {
        guard i < m.numberOfRanges else { return nil }
        let r = m.range(at: i)
        if r.location == NSNotFound { return nil }
        return ns.substring(with: r)
    }

    public var toan: String { ns.substring(with: m.range) }
    public var batDau: Int { m.range.location }
    public var ketThuc: Int { m.range.location + m.range.length }
}

// MARK: - kí tự kiểu Java

@inline(__always) func laChu(_ u: Unicode.Scalar) -> Bool {
    switch u.properties.generalCategory {
    case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter: return true
    default: return false
    }
}

@inline(__always) func laSo(_ u: Unicode.Scalar) -> Bool {
    u.properties.generalCategory == .decimalNumber
}

@inline(__always) func laChuHoacSo(_ u: Unicode.Scalar) -> Bool { laChu(u) || laSo(u) }

@inline(__always) func laHoaJ(_ u: Unicode.Scalar) -> Bool { u.properties.isUppercase }

@inline(__always) func laThuongJ(_ u: Unicode.Scalar) -> Bool { u.properties.isLowercase }

@inline(__always) func laKhoangTrang(_ u: Unicode.Scalar) -> Bool {
    u == " " || u == "\t" || u == "\n" || u == "\r" || u == "\u{0B}" || u == "\u{0C}"
        || u.properties.isWhitespace
}

extension String {
    /// Độ dài theo đơn vị UTF-16 như Java String.length().
    var dai16: Int { (self as NSString).length }

    func catPhai() -> String {
        var s = self
        while let c = s.unicodeScalars.last, laKhoangTrang(c) { s.unicodeScalars.removeLast() }
        return s
    }

    func gon() -> String {   // Java trim(): bỏ kí tự <= ' ' hai đầu
        var sc = Substring(self).unicodeScalars
        while let c = sc.first, c.value <= 32 { sc.removeFirst() }
        while let c = sc.last, c.value <= 32 { sc.removeLast() }
        return String(String.UnicodeScalarView(sc))
    }

    var nfc: String { precomposedStringWithCanonicalMapping }

    var thuong: String { lowercased() }

    /// Java String.hashCode trên UTF-16.
    var bamJava: Int32 {
        var h: Int32 = 0
        for c in utf16 { h = h &* 31 &+ Int32(c) }
        return h
    }
}

// MARK: - java.util.Random (cùng dãy số với bản Android khi đặt hạt giống)

public final class JavaRandom {
    private var seed: Int64
    private var coGauss = false
    private var gaussDuTru = 0.0

    public init(_ hat: Int64) {
        seed = (hat ^ 0x5DEECE66D) & ((1 << 48) - 1)
    }

    public convenience init() {
        self.init(Int64.random(in: Int64.min...Int64.max))
    }

    private func next(_ bits: Int) -> Int32 {
        seed = (seed &* 0x5DEECE66D &+ 0xB) & ((1 << 48) - 1)
        return Int32(truncatingIfNeeded: seed >> (48 - bits))
    }

    public func nextDouble() -> Double {
        let a = Int64(next(26)), b = Int64(next(27))
        return Double((a << 27) + b) * 0x1.0p-53
    }

    public func nextGaussian() -> Double {
        if coGauss {
            coGauss = false
            return gaussDuTru
        }
        var v1 = 0.0, v2 = 0.0, s = 0.0
        repeat {
            v1 = 2 * nextDouble() - 1
            v2 = 2 * nextDouble() - 1
            s = v1 * v1 + v2 * v2
        } while s >= 1 || s == 0
        let mul = (-2 * Foundation.log(s) / s).squareRoot()   // StrictMath.log ~ log
        gaussDuTru = v2 * mul
        coGauss = true
        return v1 * mul
    }
}

// MARK: - đọc tệp zip (docx, npz) bằng Compression của Apple

#if canImport(Compression)
import Compression
#endif

public enum LoiTep: Error, LocalizedError {
    case hong(String)
    public var errorDescription: String? {
        switch self { case .hong(let s): return s }
    }
}

public struct Zip {
    public struct Muc {
        public let ten: String
        let phuongPhap: UInt16
        let coNen: Int
        let goc: Int
        let viTriDauMuc: Int
    }

    let du: Data
    public private(set) var cacMuc: [Muc] = []

    public init(_ du: Data) throws {
        self.du = du
        let n = du.count
        guard n >= 22 else { throw LoiTep.hong("Tệp zip hỏng") }
        // tìm End Of Central Directory
        var eocd = -1
        var i = n - 22
        while i >= max(0, n - 22 - 65_536) {
            if u32(i) == 0x0605_4b50 { eocd = i; break }
            i -= 1
        }
        guard eocd >= 0 else { throw LoiTep.hong("Không phải tệp zip") }
        let soMuc = Int(u16(eocd + 10))
        var p = Int(u32(eocd + 16))
        for _ in 0..<soMuc {
            guard p + 46 <= n, u32(p) == 0x0201_4b50 else { throw LoiTep.hong("Mục lục zip hỏng") }
            let pp = u16(p + 10)
            let nen = Int(u32(p + 20)), goc = Int(u32(p + 24))
            let lt = Int(u16(p + 28)), le = Int(u16(p + 30)), lc = Int(u16(p + 32))
            let dauMuc = Int(u32(p + 42))
            let ten = String(decoding: du[(du.startIndex + p + 46)..<(du.startIndex + p + 46 + lt)], as: UTF8.self)
            cacMuc.append(Muc(ten: ten, phuongPhap: pp, coNen: nen, goc: goc, viTriDauMuc: dauMuc))
            p += 46 + lt + le + lc
        }
    }

    private func u16(_ o: Int) -> UInt16 {
        UInt16(du[du.startIndex + o]) | (UInt16(du[du.startIndex + o + 1]) << 8)
    }

    private func u32(_ o: Int) -> UInt32 {
        UInt32(u16(o)) | (UInt32(u16(o + 2)) << 16)
    }

    public func doc(_ ten: String) throws -> Data? {
        guard let m = cacMuc.first(where: { $0.ten == ten }) else { return nil }
        return try doc(m)
    }

    public func doc(_ m: Muc) throws -> Data {
        let p = m.viTriDauMuc
        guard u32(p) == 0x0403_4b50 else { throw LoiTep.hong("Mục zip hỏng: \(m.ten)") }
        let lt = Int(u16(p + 26)), le = Int(u16(p + 28))
        let a = du.startIndex + p + 30 + lt + le
        let nen = du[a..<(a + m.coNen)]
        if m.phuongPhap == 0 { return Data(nen) }
        guard m.phuongPhap == 8 else { throw LoiTep.hong("Kiểu nén zip chưa hỗ trợ") }
        #if canImport(Compression)
        var ra = Data(count: max(m.goc, 1))
        let viet = ra.withUnsafeMutableBytes { (dich: UnsafeMutableRawBufferPointer) -> Int in
            nen.withUnsafeBytes { (nguon: UnsafeRawBufferPointer) -> Int in
                compression_decode_buffer(dich.bindMemory(to: UInt8.self).baseAddress!, m.goc,
                                          nguon.bindMemory(to: UInt8.self).baseAddress!, m.coNen,
                                          nil, COMPRESSION_ZLIB)
            }
        }
        guard viet == m.goc else { throw LoiTep.hong("Giải nén lỗi: \(m.ten)") }
        ra.count = m.goc
        return ra
        #else
        throw LoiTep.hong("Không có thư viện giải nén")
        #endif
    }
}
