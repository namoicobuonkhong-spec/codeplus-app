// Hậu kỳ âm thanh (lọc, độ sáng, chuẩn hoá âm lượng an toàn, đổi tần số mẫu) — chép sát ThongSoAmThanh.java,
// cùng bộ ghi WAV và M4A.
import Foundation
#if canImport(AVFoundation)
import AVFoundation
#endif

public struct HauKy: Codable, Equatable {
    public var bat = true
    public var chuanHoa = true
    public var mucChuan: Double = -20      // dBFS (RMS phần có tiếng)
    public var amLuong: Double = 0         // dB
    public var locTram: Double = 70        // Hz, 0 = tắt
    public var sang: Double = 1.5          // dB high-shelf 3 kHz
    public init() {}
}

public enum AmThanh {
    static let TRAN_DINH = 0.84    // −1,5 dBFS

    public static func xuLy(_ x: [Float], _ sr: Int, _ hk: HauKy) -> [Float] {
        if x.isEmpty { return x }
        var y = x
        if !hk.bat {
            for i in 0..<y.count { y[i] = max(-1, min(1, y[i])) }
            return y
        }
        var tb = 0.0
        for v in y { tb += Double(v) }
        tb /= Double(y.count)
        for i in 0..<y.count { y[i] -= Float(tb) }
        if hk.locTram > 0 { biquad(&y, sr, hk.locTram, thongCao: true, dbGain: 0) }
        if abs(hk.sang) > 0.01 { biquad(&y, sr, 3000, thongCao: false, dbGain: hk.sang) }
        var g = 1.0, dinh = 0.0
        for v in y { dinh = max(dinh, Double(abs(v))) }
        if dinh < 1e-6 { return y }
        if hk.chuanHoa {
            var s = 0.0
            var n = 0
            for v in y where abs(v) > 0.01 {
                s += Double(v) * Double(v)
                n += 1
            }
            if n > sr / 20 {
                let rms = (s / Double(n)).squareRoot()
                g = pow(10, hk.mucChuan / 20) / max(rms, 1e-6)
                g = min(g, 4.0)
            }
        }
        g *= pow(10, hk.amLuong / 20)
        g = min(g, TRAN_DINH / dinh)
        let gf = Float(g)
        for i in 0..<y.count { y[i] *= gf }
        let f = min(Int(0.008 * Double(sr)), y.count / 2)
        if f > 0 {
            for i in 0..<f {
                let r = Float(i) / Float(f)
                y[i] *= r
                y[y.count - 1 - i] *= r
            }
        }
        return y
    }

    /// Biquad RBJ: thông cao (Butterworth) hoặc high-shelf.
    static func biquad(_ x: inout [Float], _ sr: Int, _ f0: Double, thongCao: Bool, dbGain: Double) {
        let w0 = 2 * Double.pi * min(f0, Double(sr) * 0.45) / Double(sr), cs = cos(w0), sn = sin(w0)
        var b0, b1, b2, a0, a1, a2: Double
        if thongCao {
            let al = sn / (2 * 0.7071)
            b0 = (1 + cs) / 2; b1 = -(1 + cs); b2 = (1 + cs) / 2
            a0 = 1 + al; a1 = -2 * cs; a2 = 1 - al
        } else {
            let A = pow(10, dbGain / 40), al = sn / 2 * 2.0.squareRoot(), sq = 2 * A.squareRoot() * al
            b0 = A * ((A + 1) + (A - 1) * cs + sq)
            b1 = -2 * A * ((A - 1) + (A + 1) * cs)
            b2 = A * ((A + 1) + (A - 1) * cs - sq)
            a0 = (A + 1) - (A - 1) * cs + sq
            a1 = 2 * ((A - 1) - (A + 1) * cs)
            a2 = (A + 1) - (A - 1) * cs - sq
        }
        b0 /= a0; b1 /= a0; b2 /= a0; a1 /= a0; a2 /= a0
        var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0
        for i in 0..<x.count {
            let v = Double(x[i])
            let o = b0 * v + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
            x2 = x1; x1 = v; y2 = y1; y1 = o
            x[i] = Float(o)
        }
    }

    /// Đổi tần số mẫu bằng nội suy sinc có cửa sổ.
    public static func doiTanSo(_ x: [Float], tu: Int, den: Int) -> [Float] {
        if tu == den || x.isEmpty { return x }
        let r = Double(den) / Double(tu)
        let n = Int((Double(x.count) * r).rounded())
        var y = [Float](repeating: 0, count: n)
        let cut = min(1.0, r) * 0.95
        let W = 16
        x.withUnsafeBufferPointer { xp in
            for i in 0..<n {
                let t = Double(i) / r
                let c = Int(floor(t))
                var s = 0.0, ws = 0.0
                for k in (c - W + 1)...(c + W) where k >= 0 && k < xp.count {
                    let d = t - Double(k)
                    let sinc = d == 0 ? 1 : sin(Double.pi * d * cut) / (Double.pi * d * cut)
                    let win = 0.5 + 0.5 * cos(Double.pi * d / Double(W))
                    let h = sinc * win
                    s += Double(xp[k]) * h
                    ws += h
                }
                y[i] = Float(ws != 0 ? s / ws : 0)
            }
        }
        return y
    }

    // MARK: ghi tệp
    public static func ghiWav(_ x: [Float], _ sr: Int, _ url: URL) throws {
        var d = Data()
        func u32(_ v: UInt32) { var le = v.littleEndian; d.append(Data(bytes: &le, count: 4)) }
        func u16(_ v: UInt16) { var le = v.littleEndian; d.append(Data(bytes: &le, count: 2)) }
        let nb = UInt32(x.count * 2)
        d.append(contentsOf: Array("RIFF".utf8)); u32(36 + nb)
        d.append(contentsOf: Array("WAVEfmt ".utf8)); u32(16); u16(1); u16(1)
        u32(UInt32(sr)); u32(UInt32(sr * 2)); u16(2); u16(16)
        d.append(contentsOf: Array("data".utf8)); u32(nb)
        var pcm = [Int16](repeating: 0, count: x.count)
        for i in 0..<x.count { pcm[i] = Int16(max(-1, min(1, x[i])) * 32767) }
        pcm.withUnsafeBytes { d.append(contentsOf: $0) }
        try d.write(to: url)
    }
}

/// Ghi âm thanh dần dần ra tệp tạm (float32) để văn bản dài không chiếm nhiều RAM; cuối cùng xuất WAV/M4A.
public final class BoGhi {
    public let sr: Int
    let tam: URL
    let fh: FileHandle
    public private(set) var soMau = 0

    public init(sr: Int, thuMucTam: URL) throws {
        self.sr = sr
        tam = thuMucTam.appendingPathComponent("ghi_\(UUID().uuidString).f32")
        FileManager.default.createFile(atPath: tam.path, contents: nil)
        fh = try FileHandle(forWritingTo: tam)
    }

    public var giay: Double { Double(soMau) / Double(sr) }

    public func them(_ x: [Float]) {
        if x.isEmpty { return }
        x.withUnsafeBytes { fh.write(Data($0)) }
        soMau += x.count
    }

    public func themLang(giay g: Double) {
        let n = Int(g * Double(sr))
        if n > 0 { them([Float](repeating: 0, count: n)) }
    }

    func docKhoi(_ xuLy: ([Float]) throws -> Void) throws {
        try fh.synchronize()
        let r = try FileHandle(forReadingFrom: tam)
        defer { try? r.close() }
        while true {
            let d = r.readData(ofLength: 4 * 48_000 * 4)
            if d.isEmpty { break }
            let x = d.withUnsafeBytes { Array($0.bindMemory(to: Float.self)) }
            try xuLy(x)
        }
    }

    public func xuatWav(_ url: URL) throws {
        try? FileManager.default.removeItem(at: url)
        FileManager.default.createFile(atPath: url.path, contents: nil)
        let w = try FileHandle(forWritingTo: url)
        defer { try? w.close() }
        var h = Data()
        func u32(_ v: UInt32) { var le = v.littleEndian; h.append(Data(bytes: &le, count: 4)) }
        func u16(_ v: UInt16) { var le = v.littleEndian; h.append(Data(bytes: &le, count: 2)) }
        let nb = UInt32(soMau * 2)
        h.append(contentsOf: Array("RIFF".utf8)); u32(36 + nb)
        h.append(contentsOf: Array("WAVEfmt ".utf8)); u32(16); u16(1); u16(1)
        u32(UInt32(sr)); u32(UInt32(sr * 2)); u16(2); u16(16)
        h.append(contentsOf: Array("data".utf8)); u32(nb)
        w.write(h)
        try docKhoi { x in
            var pcm = [Int16](repeating: 0, count: x.count)
            for i in 0..<x.count { pcm[i] = Int16(max(-1, min(1, x[i])) * 32767) }
            pcm.withUnsafeBytes { w.write(Data($0)) }
        }
    }

    #if canImport(AVFoundation)
    /// M4A (AAC) — mở được trên mọi máy, CapCut, Files.
    public func xuatM4A(_ url: URL, bitrate: Int = 192_000) throws {
        try? FileManager.default.removeItem(at: url)
        let caiDat: [String: Any] = [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: sr,
                                     AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: bitrate,
                                     AVEncoderAudioQualityKey: AVAudioQuality.max.rawValue]
        let f = try AVAudioFile(forWriting: url, settings: caiDat, commonFormat: .pcmFormatFloat32, interleaved: false)
        let dd = f.processingFormat
        try docKhoi { x in
            guard let b = AVAudioPCMBuffer(pcmFormat: dd, frameCapacity: AVAudioFrameCount(x.count)) else { return }
            b.frameLength = AVAudioFrameCount(x.count)
            x.withUnsafeBufferPointer { src in
                b.floatChannelData![0].update(from: src.baseAddress!, count: x.count)
            }
            try f.write(from: b)
        }
    }
    #endif

    public func xoa() {
        try? fh.close()
        try? FileManager.default.removeItem(at: tam)
    }
}
