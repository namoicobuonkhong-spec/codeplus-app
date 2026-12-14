// VieNeu-TTS v3 Nano chạy trên máy: 4 mô hình ONNX (text_encoder, duration_predictor, vector_estimator,
// codec_decoder) + vòng flow-matching Euler có classifier-free guidance — chép sát VieNeuNano.java
// (bản Android, vốn chép từ vieneu/v3nano.py). Âm thanh ra 24 kHz.
import Foundation
import onnxruntime_objc

public struct Giong {
    public let ten: String
    public let moTa: String
    public let gioi: String
    let spk: [Float]
    let style: [Float]

    public var nhan: String {
        moTa.isEmpty ? ten : ten + "  ·  " + moTa.replacingOccurrences(of: ten + " ", with: "")
    }
}

public struct ThongSoNano: Codable, Equatable {
    public var buoc = 16
    public var sway: Double = 0
    public var cfg: Double = 3.0
    public var nhieu: Double = 1.0       // "nhiệt độ"
    public var hat = -1                  // < 0: ngẫu nhiên
    public var khucToiDa = 140
    public var luong = 4                 // số luồng CPU cho ONNX Runtime
    public init() {}
}

public final class VieNeuNano {
    public static let KHO = "https://huggingface.co/pnnbao-ump/VieNeu-TTS-v3-Nano/resolve/main/"
    public static let TEP = ["config.json", "constants.npz", "text_encoder.onnx",
                             "duration_predictor.onnx", "codec_decoder.onnx", "vector_estimator.onnx"]
    public static let TAN_SO = 24000
    static let MAX_CHUNK_S = 15.0
    static let MIN_FRAMES = 2

    let env: ORTEnv
    let sText: ORTSession, sDur: ORTSession, sVe: ORTSession, sDec: ORTSession
    let oText: String, oDur: String, oVe: String, oDec: String
    var vocab: [UInt32: Int64] = [:]
    let bos: Int64, eos: Int64, pad: Int64
    let fps: Double
    let nullSpk: [Float], nullStyle: [Float]
    let styleS: Int, styleC: Int
    var nullCtx: [Float] = []
    var nullCtxShape: [NSNumber] = []
    public let g2p: G2PViet
    public private(set) var dsGiong: [Giong] = []
    public var giong: Giong
    public var ts = ThongSoNano()
    let ngauNhien = JavaRandom()
    let khoaChay = NSLock()

    // MARK: tệp mô hình
    public static func daTai(_ thuMuc: URL) -> Bool {
        TEP.allSatisfy { FileManager.default.fileExists(atPath: thuMuc.appendingPathComponent($0).path) }
    }

    /// thuMucMoHinh: 6 tệp tải từ HuggingFace; thuMucTaiNguyen: g2p.bin, top_en.txt, viet_tat.txt, giong.bin.
    public init(thuMucMoHinh d: URL, thuMucTaiNguyen r: URL, giongThem: [URL] = [], luong: Int = 4) throws {
        // 1. G2P
        g2p = try G2PViet(tuDien: r.appendingPathComponent("g2p.bin"),
                          tuTiengAnhThongDung: VieNeuNano.docDong(r.appendingPathComponent("top_en.txt")))
        g2p.napVietTat(VieNeuNano.docDong(r.appendingPathComponent("viet_tat.txt")))
        // 2. giọng
        var ds: [Giong] = []
        try VieNeuNano.napGiong(Data(contentsOf: r.appendingPathComponent("giong.bin")), vao: &ds)
        for u in giongThem.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            if let du = try? Data(contentsOf: u) { try? VieNeuNano.napGiong(du, vao: &ds) }
        }
        guard let g0 = ds.first else { throw LoiTep.hong("Không có giọng nào") }
        dsGiong = ds
        giong = g0
        // 3. cấu hình + hằng số
        let cj = try JSONSerialization.jsonObject(with: Data(contentsOf: d.appendingPathComponent("config.json"))) as? [String: Any] ?? [:]
        if let voc = cj["vocab"] as? [String: Any] {
            for (k, v) in voc where k.unicodeScalars.count == 1 {
                if let n = (v as? NSNumber)?.int64Value { vocab[k.unicodeScalars.first!.value] = n }
            }
        }
        bos = (cj["bos_id"] as? NSNumber)?.int64Value ?? 1
        eos = (cj["eos_id"] as? NSNumber)?.int64Value ?? 2
        pad = (cj["pad_id"] as? NSNumber)?.int64Value ?? 0
        fps = (cj["flow_fps"] as? NSNumber)?.doubleValue ?? (24000.0 / 256 / 6)
        let (hs, hd) = try VieNeuNano.docNpz(Data(contentsOf: d.appendingPathComponent("constants.npz")))
        guard let ns = hs["null_spk"], let nst = hs["null_style"], let sh = hd["null_style"], sh.count >= 2 else {
            throw LoiTep.hong("constants.npz thiếu null_spk/null_style")
        }
        nullSpk = ns
        nullStyle = nst
        styleS = sh[sh.count - 2]
        styleC = sh[sh.count - 1]
        // 4. ONNX Runtime
        env = try ORTEnv(loggingLevel: .warning)
        let so = try ORTSessionOptions()
        try so.setGraphOptimizationLevel(.all)
        try so.setIntraOpNumThreads(Int32(max(1, min(6, luong))))
        try? so.addConfigEntry(withKey: "session.intra_op.allow_spinning", value: "0")
        func mo(_ t: String) throws -> ORTSession {
            try ORTSession(env: env, modelPath: d.appendingPathComponent(t).path, sessionOptions: so)
        }
        sText = try mo("text_encoder.onnx")
        sDur = try mo("duration_predictor.onnx")
        sVe = try mo("vector_estimator.onnx")
        sDec = try mo("codec_decoder.onnx")
        oText = try sText.outputNames()[0]
        oDur = try sDur.outputNames()[0]
        oVe = try sVe.outputNames()[0]
        oDec = try sDec.outputNames()[0]
        // ngữ cảnh "không điều kiện"
        let tIds = try VieNeuNano.taoLong([bos, eos], [1, 2])
        let tSt = try VieNeuNano.taoFloat(nullStyle, [1, styleS, styleC])
        let r0 = try sText.run(withInputs: ["ids": tIds, "style": tSt], outputNames: [oText], runOptions: nil)
        guard let o = r0[oText] else { throw LoiTep.hong("text_encoder không trả kết quả") }
        nullCtx = try VieNeuNano.layFloat(o)
        nullCtxShape = try o.tensorTypeAndShapeInfo().shape
    }

    static func docDong(_ u: URL) throws -> [String] {
        try String(contentsOf: u, encoding: .utf8).components(separatedBy: .newlines).filter { !$0.isEmpty }
    }

    /// Đọc tệp giọng VNV1 (giọng trùng tên thì thay).
    @discardableResult
    public static func napGiong(_ du: Data, vao ds: inout [Giong]) throws -> Int {
        var p = du.startIndex
        func doc(_ n: Int) throws -> Data {
            guard p + n <= du.endIndex else { throw LoiTep.hong("Tệp giọng hỏng") }
            defer { p += n }
            return du[p..<(p + n)]
        }
        func i32() throws -> Int {
            let b = try doc(4)
            return Int(Int32(bitPattern: b.withUnsafeBytes { $0.loadUnaligned(as: UInt32.self) }.littleEndian))
        }
        func fl(_ n: Int) throws -> [Float] {
            let b = try doc(n * 4)
            return b.withUnsafeBytes { raw in (0..<n).map { Float(bitPattern: raw.loadUnaligned(fromByteOffset: $0 * 4, as: UInt32.self).littleEndian) } }
        }
        guard try doc(4) == Data("VNV1".utf8) else { throw LoiTep.hong("Không phải tệp giọng (.bin) của app") }
        let n = try i32()
        guard n > 0 && n <= 1000 else { throw LoiTep.hong("Tệp giọng hỏng") }
        for _ in 0..<n {
            let meta = try doc(try i32())
            let j = (try? JSONSerialization.jsonObject(with: meta)) as? [String: Any] ?? [:]
            let g = Giong(ten: j["ten"] as? String ?? "?", moTa: j["mo_ta"] as? String ?? "", gioi: j["gioi"] as? String ?? "",
                          spk: try fl(192), style: try fl(50 * 256))
            ds.removeAll { $0.ten == g.ten }
            ds.append(g)
        }
        return n
    }

    /// Đọc .npz (zip các .npy) — chỉ lấy mảng số thực.
    static func docNpz(_ du: Data) throws -> ([String: [Float]], [String: [Int]]) {
        let z = try Zip(du)
        var ra: [String: [Float]] = [:], hinh: [String: [Int]] = [:]
        for m in z.cacMuc {
            let b = try z.doc(m)
            guard b.count >= 10, b[b.startIndex] == 0x93 else { continue }
            let bb = [UInt8](b)
            let major = bb[6]
            let hl: Int, off: Int
            if major == 1 {
                hl = Int(bb[8]) | Int(bb[9]) << 8
                off = 10
            } else {
                hl = Int(bb[8]) | Int(bb[9]) << 8 | Int(bb[10]) << 16 | Int(bb[11]) << 24
                off = 12
            }
            let h = String(decoding: bb[off..<(off + hl)], as: UTF8.self)
            let dataOff = off + hl
            guard let descr = Re("'descr':\\s*'([^']*)'").khopDau(h).flatMap({ Khop($0, h as NSString)[1] }),
                  let shp = Re("'shape':\\s*\\(([^)]*)\\)").khopDau(h).flatMap({ Khop($0, h as NSString)[1] }) else { continue }
            let dims = shp.split(separator: ",").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
            let cnt = dims.reduce(1, *)
            var v = [Float](repeating: 0, count: cnt)
            if descr == "<f4" {
                for i in 0..<cnt {
                    let o = dataOff + 4 * i
                    v[i] = Float(bitPattern: UInt32(bb[o]) | UInt32(bb[o + 1]) << 8 | UInt32(bb[o + 2]) << 16 | UInt32(bb[o + 3]) << 24)
                }
            } else if descr == "<f8" {
                for i in 0..<cnt {
                    let o = dataOff + 8 * i
                    var u: UInt64 = 0
                    for k in 0..<8 { u |= UInt64(bb[o + k]) << (8 * UInt64(k)) }
                    v[i] = Float(Double(bitPattern: u))
                }
            } else { continue }
            let ten = m.ten.hasSuffix(".npy") ? String(m.ten.dropLast(4)) : m.ten
            ra[ten] = v
            hinh[ten] = dims
        }
        return (ra, hinh)
    }

    // MARK: tensor
    static func taoFloat(_ v: [Float], _ shape: [Int]) throws -> ORTValue {
        let d = v.withUnsafeBytes { NSMutableData(bytes: $0.baseAddress!, length: $0.count) }
        return try ORTValue(tensorData: d, elementType: .float, shape: shape.map { NSNumber(value: $0) })
    }

    static func taoFloat(_ v: [Float], _ shape: [NSNumber]) throws -> ORTValue {
        let d = v.withUnsafeBytes { NSMutableData(bytes: $0.baseAddress!, length: $0.count) }
        return try ORTValue(tensorData: d, elementType: .float, shape: shape)
    }

    static func taoLong(_ v: [Int64], _ shape: [Int]) throws -> ORTValue {
        let d = v.withUnsafeBytes { NSMutableData(bytes: $0.baseAddress!, length: $0.count) }
        return try ORTValue(tensorData: d, elementType: .int64, shape: shape.map { NSNumber(value: $0) })
    }

    static func taoBool(_ v: [Bool]) throws -> ORTValue {
        let b: [UInt8] = v.map { $0 ? 1 : 0 }
        let d = b.withUnsafeBytes { NSMutableData(bytes: $0.baseAddress!, length: $0.count) }
        return try ORTValue(tensorData: d, elementType: .bool, shape: [1, NSNumber(value: v.count)])
    }

    static func layFloat(_ t: ORTValue) throws -> [Float] {
        let d = try t.tensorData() as Data
        return d.withUnsafeBytes { Array($0.bindMemory(to: Float.self)) }
    }

    // MARK: đọc
    public var tanSo: Int { VieNeuNano.TAN_SO }

    public func amVi(_ cau: String) -> String { g2p.amVi(cau) }

    func maHoa(_ phones: String) -> [Int64] {
        var ids: [Int64] = [bos]
        for u in phones.unicodeScalars {
            if let id = vocab[u.value] { ids.append(id) }
        }
        ids.append(eos)
        return ids
    }

    /// Một câu (đã qua ChuanHoa) -> âm thanh 24 kHz; tự cắt câu quá dài theo dấu phẩy.
    public func doc(_ cau: String, tocDo: Double) throws -> [Float] {
        let doan = VieNeuNano.catDoan(cau, max(40, ts.khucToiDa))
        if doan.count == 1 { return try docMotDoan(doan[0], tocDo: tocDo) }
        var ra: [Float] = []
        let nghi = [Float](repeating: 0, count: Int(0.12 * Double(VieNeuNano.TAN_SO)))
        for d in doan {
            ra += try docMotDoan(d, tocDo: tocDo)
            ra += nghi
        }
        return ra
    }

    static let reSauDau = Re("(?<=[,;:])\\s+")
    static let reKT = Re("\\s+")

    static func catDoan(_ cau: String, _ toiDa: Int) -> [String] {
        if cau.dai16 <= toiDa { return [cau] }
        var ra: [String] = []
        var cur = ""
        for m in reSauDau.tach(cau) {
            if !cur.isEmpty && cur.dai16 + 1 + m.dai16 > toiDa {
                ra.append(cur)
                cur = ""
            }
            if m.dai16 > toiDa {
                for w in reKT.tach(m) {
                    if !cur.isEmpty && cur.dai16 + 1 + w.dai16 > toiDa {
                        ra.append(cur)
                        cur = ""
                    }
                    if !cur.isEmpty { cur += " " }
                    cur += w
                }
                continue
            }
            if !cur.isEmpty { cur += " " }
            cur += m
        }
        if !cur.isEmpty { ra.append(cur) }
        return ra
    }

    static let reRong = Re("[\\s.,!?]")

    public func docMotDoan(_ vanBan: String, tocDo: Double) throws -> [Float] {
        let ph = g2p.amVi(vanBan)
        if VieNeuNano.reRong.thayHet(ph, "").isEmpty { return [] }
        return try docAmVi(ph, tocDo: tocDo)
    }

    /// Chuỗi âm vị -> âm thanh (đúng OnnxV3NanoEngine.infer).
    public func docAmVi(_ ph: String, tocDo: Double) throws -> [Float] {
        khoaChay.lock()
        defer { khoaChay.unlock() }
        let g = giong
        let t = ts
        let ids = maHoa(ph)
        let L = ids.count
        let mask = ids.map { $0 != pad }
        let nullMask = [bos != pad, eos != pad]

        let tIds = try VieNeuNano.taoLong(ids, [1, L])
        let tStyle = try VieNeuNano.taoFloat(g.style, [1, styleS, styleC])
        let tSpk = try VieNeuNano.taoFloat(g.spk, [1, 192])
        let tMask = try VieNeuNano.taoBool(mask)
        let tNullCtx = try VieNeuNano.taoFloat(nullCtx, nullCtxShape)
        let tNullMask = try VieNeuNano.taoBool(nullMask)
        let tNullSpk = try VieNeuNano.taoFloat(nullSpk, [1, 192])
        let tNullStyle = try VieNeuNano.taoFloat(nullStyle, [1, styleS, styleC])

        guard let ctx = try sText.run(withInputs: ["ids": tIds, "style": tStyle], outputNames: [oText], runOptions: nil)[oText]
        else { throw LoiTep.hong("text_encoder lỗi") }
        guard let rd = try sDur.run(withInputs: ["ctx": ctx, "ctx_mask": tMask, "spk": tSpk], outputNames: [oDur],
                                    runOptions: nil)[oDur] else { throw LoiTep.hong("duration_predictor lỗi") }
        let logS = Double(try VieNeuNano.layFloat(rd)[0])
        let secs = min(exp(logS) / max(tocDo, 1e-3), VieNeuNano.MAX_CHUNK_S)
        let T = max(VieNeuNano.MIN_FRAMES, Int((secs * fps).rounded()))

        let D = 144
        var x = [Float](repeating: 0, count: D * T)
        let rnd = t.hat >= 0 ? JavaRandom(Int64(t.hat) &* 1_000_003 &+ Int64(ph.bamJava)) : ngauNhien
        let hs = Float(t.nhieu)
        for i in 0..<x.count { x[i] = Float(rnd.nextGaussian()) * hs }
        let n = max(1, t.buoc)
        var tg = [Double](repeating: 0, count: n + 1)
        for i in 0...n {
            let u = Double(i) / Double(n)
            tg[i] = u + t.sway * (cos(Double.pi / 2 * u) - 1 + u)
        }
        let xs = [1, D, T]
        let cfg = Float(t.cfg)
        for i in 0..<n {
            let tx = try VieNeuNano.taoFloat(x, xs)
            let tt = try VieNeuNano.taoFloat([Float(tg[i])], [1])
            guard let rv = try sVe.run(withInputs: ["x": tx, "t": tt, "ctx": ctx, "ctx_mask": tMask, "spk": tSpk, "style": tStyle],
                                       outputNames: [oVe], runOptions: nil)[oVe] else { throw LoiTep.hong("vector_estimator lỗi") }
            var v = try VieNeuNano.layFloat(rv)
            if cfg > 0 {
                guard let ru = try sVe.run(withInputs: ["x": tx, "t": tt, "ctx": tNullCtx, "ctx_mask": tNullMask,
                                                       "spk": tNullSpk, "style": tNullStyle],
                                           outputNames: [oVe], runOptions: nil)[oVe] else { throw LoiTep.hong("vector_estimator lỗi") }
                let vu = try VieNeuNano.layFloat(ru)
                for k in 0..<v.count { v[k] = vu[k] + cfg * (v[k] - vu[k]) }
            }
            let dt = Float(tg[i + 1] - tg[i])
            for k in 0..<x.count { x[k] += dt * v[k] }
        }
        let tx = try VieNeuNano.taoFloat(x, xs)
        guard let rw = try sDec.run(withInputs: ["x": tx], outputNames: [oDec], runOptions: nil)[oDec]
        else { throw LoiTep.hong("codec_decoder lỗi") }
        var wav = try VieNeuNano.layFloat(rw)
        for i in 0..<wav.count { wav[i] = max(-1, min(1, wav[i])) }
        return VieNeuNano.catLangVaFade(wav, VieNeuNano.TAN_SO)
    }

    /// trim_and_fade của vieneu_utils (-45 dB, giữ 0,04 s, fade 0,015 s).
    static func catLangVaFade(_ w: [Float], _ sr: Int) -> [Float] {
        if w.isEmpty { return w }
        let win = max(1, Int(0.01 * Double(sr)))
        let nWin = w.count / win
        let nguong = pow(10, -45.0 / 20)
        var dau = -1, cuoi = -1
        for k in 0..<nWin {
            var s = 0.0
            for i in (k * win)..<((k + 1) * win) { s += Double(abs(w[i])) }
            if s / Double(win) > nguong {
                if dau < 0 { dau = k }
                cuoi = k
            }
        }
        var lead: Int, tail: Int
        if nWin == 0 || dau < 0 {
            lead = w.count
            tail = 0
        } else {
            lead = dau * win
            tail = w.count - (cuoi + 1) * win
        }
        let giu = Int(0.04 * Double(sr))
        let a = max(0, lead - giu)
        let b = w.count - max(0, tail - giu)
        if b <= a { return [] }
        var o = Array(w[a..<b])
        let n = min(Int(0.015 * Double(sr)), o.count / 2)
        if n > 0 {
            for i in 0..<n {
                let r = Float(0.5 - 0.5 * cos(Double.pi * Double(i) / Double(max(1, n - 1))))
                o[i] *= r
                o[o.count - 1 - i] *= r
            }
        }
        return o
    }

    /// Thêm giọng từ tệp .bin (tạo trên máy tính ở thẻ "📱 Giọng cho điện thoại").
    public func themGiong(_ du: Data) throws -> Int {
        var ds = dsGiong
        let n = try VieNeuNano.napGiong(du, vao: &ds)
        dsGiong = ds
        return n
    }
}
