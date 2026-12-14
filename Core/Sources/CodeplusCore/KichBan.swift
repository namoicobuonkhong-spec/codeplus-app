// Tách kịch bản thành các mục đọc (câu đã chuẩn hoá, khoảng nghỉ) — chép sát KichBan.java. Đọc .docx/.txt/.srt.
import Foundation

public enum KichBan {

    /// Một mục: câu cần đọc (chu != nil) hoặc khoảng lặng (nghiMs > 0). goc == "¶": hết đoạn; "##…": tiêu đề.
    public struct Muc {
        public let goc: String
        public let chu: String?
        public let nghiMs: Int

        public init(_ goc: String, _ chu: String?, _ nghiMs: Int) {
            self.goc = goc
            self.chu = chu
            self.nghiMs = nghiMs
        }
    }

    static let THE_NGHI = Re("(?i)\\[nghỉ\\s+([\\d.,]+)\\s*s?\\]")
    static let THE_GIONG = Re("(?i)^\\s*\\[giọng\\s*:[^\\]]*\\]\\s*")
    static let TACH_CAU = Re("(?<=[.!?…])\\s+(?=[\"“(\\[\\p{Lu}0-9])")
    static let DONG = Re("\\r?\\n")
    static let KHONG_CHU = Re("[\\s\\p{P}]")

    public static func tach(_ vanBan: String, _ tuDien: [ChuanHoa.Muc]?, nghiCauMs: Int, nghiDoanMs: Int) -> [Muc] {
        var ds: [Muc] = []
        for dong in DONG.tach(vanBan) {
            var d = dong.gon()
            if d.isEmpty || d.hasPrefix("//") { continue }
            if d.hasPrefix("##") {
                if !ds.isEmpty { ds.append(Muc(d, nil, max(800, nghiDoanMs + nghiCauMs))) }
                continue
            }
            d = THE_GIONG.thayDau(d, "")
            let ns = d as NSString
            var vt = 0
            for mm in THE_NGHI.cacKhop(d) {
                let m = Khop(mm, ns)
                themCau(&ds, ns.substring(with: NSRange(location: vt, length: m.batDau - vt)), tuDien, nghiCauMs)
                if let s = m[1], let giay = Double(s.replacingOccurrences(of: ",", with: ".")) {
                    ds.append(Muc(m.toan, nil, Int(min(giay, 10) * 1000)))
                }
                vt = m.ketThuc
            }
            themCau(&ds, ns.substring(from: vt), tuDien, nghiCauMs)
            // hết đoạn: khoảng nghỉ tự động cuối cùng thành nghỉ đoạn
            if let k = ds.indices.last, ds[k].chu == nil, ds[k].goc.isEmpty {
                ds[k] = Muc("¶", nil, nghiDoanMs)
            }
        }
        return ds
    }

    /// Gộp các câu liền nhau trong cùng một đoạn thành khúc ≤ toiDa kí tự (khúc ngắn hơn toiThieu luôn được gộp).
    public static func gopCau(_ ds: [Muc], toiDa: Int, toiThieu: Int) -> [Muc] {
        var ra: [Muc] = []
        var i = 0
        while i < ds.count {
            let m = ds[i]
            guard let c0 = m.chu else {
                ra.append(m)
                i += 1
                continue
            }
            var goc = m.goc, chu = c0
            var j = i + 1
            while j + 1 < ds.count, ds[j].chu == nil, ds[j].goc.isEmpty, let tiep = ds[j + 1].chu {
                let ngan = chu.dai16 < toiThieu || tiep.dai16 < toiThieu
                let dai = chu.dai16 + 1 + tiep.dai16
                if dai > toiDa && !(ngan && dai <= toiDa + toiThieu) { break }
                chu += " " + tiep
                goc += " " + ds[j + 1].goc
                j += 2
            }
            ra.append(Muc(goc, chu, 0))
            i = j
        }
        return ra
    }

    static func themCau(_ ds: inout [Muc], _ doan0: String, _ tuDien: [ChuanHoa.Muc]?, _ nghiCauMs: Int) {
        let doan = doan0.gon()
        if doan.isEmpty { return }
        for c in TACH_CAU.tach(doan) {
            let cau = c.gon()
            if cau.isEmpty { continue }
            let chu = ChuanHoa.chuanHoa(cau, tuDien)
            if KHONG_CHU.thayHet(chu, "").isEmpty { continue }
            ds.append(Muc(cau, chu, 0))
            if nghiCauMs > 0 { ds.append(Muc("", nil, nghiCauMs)) }
        }
    }

    public static func soCau(_ ds: [Muc]) -> Int { ds.filter { $0.chu != nil }.count }

    // MARK: đọc tệp
    static let reDoan = Re("<w:p[ >].*?</w:p>|<w:p/>", .dotMatchesLineSeparators)
    static let reChu = Re("<w:t(?: [^>]*)?>(.*?)</w:t>|<w:tab/>|<w:br/>", .dotMatchesLineSeparators)
    static let reKieu = Re("<w:pStyle w:val=\"([^\"]+)\"")
    static let reU = Re("u\\d.*")

    /// .docx -> văn bản; đoạn có kiểu Heading/Tiêu đề thành "## …".
    public static func docDocx(_ du: Data) throws -> String {
        let z = try Zip(du)
        guard let x = try z.doc("word/document.xml") else { throw LoiTep.hong("Không đọc được nội dung tệp Word (.docx)") }
        let xml = String(decoding: x, as: UTF8.self)
        var out = ""
        let ns = xml as NSString
        for pm in reDoan.cacKhop(xml) {
            let doan = ns.substring(with: pm.range)
            let dn = doan as NSString
            var s = ""
            for cm in reChu.cacKhop(doan) {
                let c = Khop(cm, dn)
                if let t = c[1] { s += t } else if c.toan.hasPrefix("<w:tab") { s += " " } else { s += "\n" }
            }
            let t = boMa(s).gon()
            if t.isEmpty {
                out += "\n"
                continue
            }
            var ten = ""
            if let k = reKieu.khopDau(doan) { ten = (Khop(k, dn)[1] ?? "").lowercased() }
            let tieuDe = ten.hasPrefix("heading") || ten.contains("title") || (ten.hasPrefix("u") && reU.khopTron(ten))
                || ten.contains("tieude") || ten.contains("tiu")
            out += (tieuDe ? "## " + t : t) + "\n"
        }
        return out
    }

    static func boMa(_ s: String) -> String {
        s.replacingOccurrences(of: "&lt;", with: "<").replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"").replacingOccurrences(of: "&apos;", with: "'")
            .replacingOccurrences(of: "&amp;", with: "&")
    }

    static let reSoDong = Re("\\d+")
    static let reThe = Re("<[^>]+>")

    /// .srt -> chỉ lấy lời.
    public static func docSrt(_ s: String) -> String {
        var out = ""
        for dong in DONG.tach(s) {
            let d = dong.gon()
            if d.isEmpty || reSoDong.khopTron(d) || d.contains("-->") { continue }
            out += reThe.thayHet(d, "") + "\n"
        }
        return out
    }

    /// Đọc tệp bất kì theo đuôi: .docx, .srt, còn lại là văn bản UTF-8.
    public static func docTep(_ url: URL) throws -> String {
        let du = try Data(contentsOf: url)
        switch url.pathExtension.lowercased() {
        case "docx": return try docDocx(du)
        case "srt": return docSrt(String(decoding: du, as: UTF8.self))
        default:
            if let s = String(data: du, encoding: .utf8) { return s }
            if let s = String(data: du, encoding: .utf16) { return s }
            return String(decoding: du, as: UTF8.self)
        }
    }
}
