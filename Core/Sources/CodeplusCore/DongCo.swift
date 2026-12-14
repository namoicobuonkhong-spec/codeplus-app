// Quy trình tạo một file thuyết minh: tách câu → đọc từng khúc → hậu kỳ → ghép khoảng nghỉ → WAV/M4A + phụ đề SRT.
import Foundation

public struct CaiDatXuat: Codable, Equatable {
    public var tocDo: Double = 1.0
    public var nghiCau: Double = 0.45      // giây
    public var nghiDoan: Double = 0.7
    public var nghiDau: Double = 0.2
    public var nghiCuoi: Double = 0.5
    public var gopCau = true               // gộp câu ngắn liền nhau đọc một lượt (tự nhiên hơn)
    public var dinhDang = "m4a"            // "m4a" | "wav"
    public var tanSoXuat = 48000           // 24000 | 44100 | 48000
    public var xuatSrt = true
    public var hauKy = HauKy()
    public init() {}
}

public struct KetQua {
    public let tep: URL
    public let srt: URL?
    public let giay: Double
    public let soCau: Int
}

public final class DongCo {
    public let nano: VieNeuNano
    public var tuDien: [ChuanHoa.Muc]? = nil
    public init(_ nano: VieNeuNano) { self.nano = nano }

    public func tachMuc(_ vanBan: String, _ cd: CaiDatXuat) -> [KichBan.Muc] {
        let ds = KichBan.tach(vanBan, tuDien, nghiCauMs: Int(cd.nghiCau * 1000), nghiDoanMs: Int(cd.nghiDoan * 1000))
        return cd.gopCau ? KichBan.gopCau(ds, toiDa: nano.ts.khucToiDa, toiThieu: 20) : ds
    }

    /// Đọc thử một câu, trả về WAV tạm.
    public func ngheThu(_ cau: String, _ cd: CaiDatXuat, _ thuMucTam: URL) throws -> URL {
        let chu = ChuanHoa.chuanHoa(cau, tuDien)
        let w = AmThanh.xuLy(try nano.doc(chu, tocDo: cd.tocDo), nano.tanSo, cd.hauKy)
        let u = thuMucTam.appendingPathComponent("nghe_thu.wav")
        var x = [Float](repeating: 0, count: Int(0.15 * Double(nano.tanSo)))
        x += w
        try AmThanh.ghiWav(x, nano.tanSo, u)
        return u
    }

    /// baoCao(đã xong, tổng, mô tả); huy() trả true để dừng.
    public func tao(_ vanBan: String, _ cd: CaiDatXuat, tenTep: String, thuMucRa: URL, thuMucTam: URL,
                    baoCao: (Int, Int, String) -> Void, huy: () -> Bool) throws -> KetQua {
        let ds = tachMuc(vanBan, cd)
        let tong = KichBan.soCau(ds)
        guard tong > 0 else { throw LoiTep.hong("Không có câu nào để đọc") }
        let srIn = nano.tanSo, srOut = cd.tanSoXuat
        let ghi = try BoGhi(sr: srOut, thuMucTam: thuMucTam)
        defer { ghi.xoa() }
        var phuDe: [(Double, Double, String)] = []
        ghi.themLang(giay: cd.nghiDau)
        var xong = 0
        let bd = Date()
        for m in ds {
            if huy() { throw CancellationError() }
            guard let chu = m.chu else {
                ghi.themLang(giay: Double(m.nghiMs) / 1000)
                continue
            }
            var w = AmThanh.xuLy(try nano.doc(chu, tocDo: cd.tocDo), srIn, cd.hauKy)
            if srOut != srIn { w = AmThanh.doiTanSo(w, tu: srIn, den: srOut) }
            let t0 = ghi.giay
            ghi.them(w)
            phuDe.append((t0, ghi.giay, m.goc))
            xong += 1
            let daQua = Date().timeIntervalSince(bd)
            let con = Double(tong - xong) * daQua / Double(xong)
            baoCao(xong, tong, String(format: "Câu %d/%d · còn khoảng %@", xong, tong, DongCo.thoiGian(con)))
        }
        ghi.themLang(giay: cd.nghiCuoi)
        try FileManager.default.createDirectory(at: thuMucRa, withIntermediateDirectories: true)
        baoCao(tong, tong, "Đang ghi tệp…")
        let duoi = cd.dinhDang == "wav" ? "wav" : "m4a"
        let tep = thuMucRa.appendingPathComponent(tenTep + "." + duoi)
        #if canImport(AVFoundation)
        if duoi == "m4a" { try ghi.xuatM4A(tep) } else { try ghi.xuatWav(tep) }
        #else
        try ghi.xuatWav(tep)
        #endif
        var srt: URL? = nil
        if cd.xuatSrt {
            let u = thuMucRa.appendingPathComponent(tenTep + ".srt")
            var s = ""
            for (i, (a, b, c)) in phuDe.enumerated() {
                s += "\(i + 1)\n\(DongCo.moc(a)) --> \(DongCo.moc(b))\n\(c)\n\n"
            }
            try s.write(to: u, atomically: true, encoding: .utf8)
            srt = u
        }
        return KetQua(tep: tep, srt: srt, giay: ghi.giay, soCau: tong)
    }

    static func moc(_ t: Double) -> String {
        let ms = Int((max(0, t) * 1000).rounded())
        return String(format: "%02d:%02d:%02d,%03d", ms / 3_600_000, ms / 60_000 % 60, ms / 1000 % 60, ms % 1000)
    }

    public static func thoiGian(_ s: Double) -> String {
        if !s.isFinite { return "…" }
        let g = Int(s.rounded())
        return g >= 60 ? "\(g / 60) phút \(g % 60) giây" : "\(g) giây"
    }
}
