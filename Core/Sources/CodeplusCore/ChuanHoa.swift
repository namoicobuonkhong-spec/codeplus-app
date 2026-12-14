// Chuẩn hoá kịch bản tiếng Việt trước khi đọc — chép sát ChuanHoa.java (bản Android).
import Foundation

public enum ChuanHoa {

    static let W = "[\\p{L}\\p{M}\\p{Nd}_]"
    static let SO = ["không", "một", "hai", "ba", "bốn", "năm", "sáu", "bảy", "tám", "chín"]
    static let DON_VI = ["", "nghìn", "triệu", "tỷ", "nghìn tỷ", "triệu tỷ"]
    static let DON_VI_DEM: Set<String> = ["phút", "giây", "giờ", "tiết", "buổi", "ngày", "tháng", "năm", "tuần",
                                          "người", "học", "bài", "câu", "điểm", "trang", "lần", "km", "m", "cm",
                                          "kg", "g", "%", "phần", "đồng", "nghìn", "triệu"]

    /// Mục từ điển cách đọc: "viết = đọc".
    public struct Muc {
        let mau: Re
        let doc: String
        let viet: String

        public init(_ viet: String, _ doc: String) {
            self.viet = viet
            self.doc = doc
            mau = Re("(?<!" + ChuanHoa.W + ")" + NSRegularExpression.escapedPattern(for: viet) + "(?!" + ChuanHoa.W + ")",
                     .caseInsensitive)
        }
    }

    // MARK: đọc số
    static func docBaSo(_ n: Int, _ dayDu: Bool) -> String {
        let tram = n / 100, chuc = (n / 10) % 10, dv = n % 10
        var p: [String] = []
        if tram > 0 || dayDu { p.append(SO[tram] + " trăm") }
        if chuc == 0 {
            if dv > 0 {
                if tram > 0 || dayDu { p.append("linh") }
                p.append(SO[dv])
            }
        } else if chuc == 1 {
            p.append("mười")
            if dv == 5 { p.append("lăm") } else if dv > 0 { p.append(SO[dv]) }
        } else {
            p.append(SO[chuc] + " mươi")
            if dv == 1 { p.append("mốt") } else if dv == 4 { p.append("tư") } else if dv == 5 { p.append("lăm") } else if dv > 0 { p.append(SO[dv]) }
        }
        return p.joined(separator: " ")
    }

    static func chuSo(_ c: Character) -> Int { Int(c.asciiValue ?? 48) - 48 }

    public static func docSo(_ s0: String) -> String {
        var s = s0
        let ky = Array(s)
        if (ky.count > 3 && ky[0] == "0") || ky.count > 18 {
            return ky.map { SO[max(0, min(9, chuSo($0)))] }.joined(separator: " ")
        }
        if ky.count > 1 && ky[0] == "0" {
            s = String(s.drop(while: { $0 == "0" }))
            if s.isEmpty { s = "0" }
        }
        guard var n = Int64(s) else { return s0 }
        if n == 0 { return "không" }
        var nhom: [Int] = []
        while n > 0 {
            nhom.append(Int(n % 1000))
            n /= 1000
        }
        var p: [String] = []
        var daCo = false
        for i in stride(from: nhom.count - 1, through: 0, by: -1) {
            let g = nhom[i]
            if g == 0 { continue }
            p.append(docBaSo(g, daCo))
            if i < DON_VI.count && !DON_VI[i].isEmpty { p.append(DON_VI[i]) }
            daCo = true
        }
        return p.joined(separator: " ")
    }

    static func docTungSo(_ s: String) -> String {
        s.map { SO[max(0, min(9, chuSo($0)))] }.joined(separator: " ")
    }

    static let reLaMa = Re("C{0,3}(XC|XL|L?X{0,3})(IX|IV|V?I{0,3})")

    static func soLaMa(_ x: String) -> Int {
        if x.isEmpty || !reLaMa.khopTron(x) { return 0 }
        let k = Array(x)
        var v = 0
        for i in 0..<k.count {
            let a = laMa(k[i])
            v += (i + 1 < k.count && laMa(k[i + 1]) > a) ? -a : a
        }
        return v
    }

    static func laMa(_ c: Character) -> Int {
        switch c {
        case "I": return 1
        case "V": return 5
        case "X": return 10
        case "L": return 50
        default: return 100
        }
    }

    static func hoaDau(_ s: String) -> String {
        guard let f = s.first else { return s }
        return String(f).uppercased() + s.dropFirst()
    }

    // MARK: chữ hoa
    static func laHoa(_ w: String) -> Bool {
        if w.dai16 < 2 { return false }
        var coChu = false
        for u in w.unicodeScalars {
            if laThuongJ(u) { return false }
            if laChu(u) { coChu = true }
        }
        return coChu
    }

    static let reTu = Re(W + "+")
    static let reNgat = Re("[.!?;\\n]")

    static func haChuHoa(_ t: String) -> String {
        let ns = t as NSString
        let tu = reTu.cacKhop(t).map { $0.range }
        var ha = [Bool](repeating: false, count: tu.count)
        func lay(_ r: NSRange) -> String { ns.substring(with: r) }
        func giua(_ a: NSRange, _ b: NSRange) -> String {
            ns.substring(with: NSRange(location: a.location + a.length, length: b.location - a.location - a.length))
        }
        for i in 0..<tu.count {
            let w = lay(tu[i])
            if !laHoa(w) { continue }
            var canh = false
            if i > 0 && laHoa(lay(tu[i - 1])) && !reNgat.co(giua(tu[i - 1], tu[i])) { canh = true }
            if i + 1 < tu.count && laHoa(lay(tu[i + 1])) && !reNgat.co(giua(tu[i], tu[i + 1])) { canh = true }
            var coDau = false
            for c in w.utf16 where c > 127 { coDau = true }
            ha[i] = canh || coDau
        }
        var out = ""
        var vt = 0
        for i in 0..<tu.count where ha[i] {
            out += ns.substring(with: NSRange(location: vt, length: tu[i].location - vt))
            out += lay(tu[i]).lowercased()
            vt = tu[i].location + tu[i].length
        }
        out += ns.substring(from: vt)
        return out
    }

    // MARK: dấu gạch
    static let reToan = Re("\\d+|[A-Za-z]{1,2}\\d*|.*[)\\]]|[(\\[].*")
    static func laToan(_ tok: String) -> Bool { reToan.khopTron(tok) }

    static let P_GACH = Re("(?<=[\\p{L}\\p{M}\\p{Nd}_)\\]])(\\s*)([-−–—])(\\s*)(?=[\\p{L}\\p{M}\\p{Nd}_(\\[])")
    static let P_TRAI = Re("([\\p{L}\\p{M}\\p{Nd}_)\\](\\[]+)$")
    static let P_PHAI = Re("^([\\p{L}\\p{M}\\p{Nd}_(\\[)\\]]+)(\\s+(" + W + "+))?")
    static let reSo = Re("\\d+")

    static func gach(_ t: String) -> String {
        let ns = t as NSString
        return P_GACH.thay(t) { m in
            let truoc = ns.substring(to: m.batDau), sau = ns.substring(from: m.ketThuc)
            let trai = P_TRAI.khopDau(truoc).map { Khop($0, truoc as NSString)[1] ?? "" } ?? ""
            var phai = "", tuSau = ""
            if let b = P_PHAI.khopDau(sau) {
                let k = Khop(b, sau as NSString)
                phai = k[1] ?? ""
                tuSau = (k[3] ?? "").lowercased()
            }
            let coCach = !(m[1] ?? "").isEmpty || !(m[3] ?? "").isEmpty
            let g = m[2] ?? ""
            if reSo.khopTron(trai) && reSo.khopTron(phai) {
                return (g == "–" || g == "—" || DON_VI_DEM.contains(tuSau)) ? " đến " : " trừ "
            } else if laToan(trai) && laToan(phai) {
                return " trừ "
            } else if !coCach && g == "-" {
                return " "
            }
            return ", "
        }
    }

    // MARK: từ điển
    public static func napTuDien(_ noiDung: String) -> [Muc] {
        var ds: [Muc] = []
        for dong0 in Re("\\r?\\n").tach(noiDung) {
            let dong = dong0.gon()
            if dong.isEmpty || dong.hasPrefix("#") || !dong.contains("=") { continue }
            let i = dong.firstIndex(of: "=")!
            let v = String(dong[..<i]).gon(), d = String(dong[dong.index(after: i)...]).gon()
            if !v.isEmpty { ds.append(Muc(v, d)) }
        }
        return ds.sorted { $0.viet.dai16 > $1.viet.dai16 }
    }

    // MARK: các mẫu của bước chuẩn hoá chính
    static let r0a = Re("^\\s*[-•●▪◦*+–—]\\s*(?=[^\\d\\s])")
    static let r0a2 = Re(":\\s*[-–—•]\\s+")
    static let r0b = Re("^\\s*([IVXLC]{1,6})\\s*[.)]\\s*")
    static let r0d1 = Re("(\\d)\\s*[–—]\\s*(\\d)")
    static let r0d2 = Re("(?<!\\d)(\\d{4})\\s*-\\s*(\\d{4})(?!\\d)")
    static let r1b = Re("(?<=[\\p{L}\\p{M}\\p{Nd}_\\]])\\[([^\\[\\]]+)\\]")
    static let r1c = Re("\\|([^|\\n]+)\\|")
    static let r3 = Re("(?<!" + W + ")O\\(([^()]*)\\)")
    static let r4 = Re("(?<![\\d/])(\\d{1,2})/(\\d{1,2})(?:/(\\d{4}))?(?![\\d/])")
    static let r4b = Re("(?i)(ngày)\\s+ngày ")
    static let r5 = Re("(?<![\\d.,])\\d{1,3}(?:\\.\\d{3})+(?!\\d|\\.\\d)")
    static let r5b = Re("(\\d)\\s*%")
    static let r6a = Re("(?<![\\d,])(\\d+),(\\d+)(?!,?\\d)")
    static let r6b = Re("(?<![\\d.])(\\d+)\\.(\\d+)(?![.\\d])")
    static let r8a = Re("(?<=[A-Za-z)])\\s*\\^\\s*2(?!\\d)")
    static let r8b = Re("(?<=[A-Za-z)])\\s*\\^\\s*3(?!\\d)")
    static let r8c = Re("\\s*\\^\\s*")
    static let toanTu: [(Re, String)] = [
        (Re("<=|≤"), " nhỏ hơn hoặc bằng "), (Re(">=|≥"), " lớn hơn hoặc bằng "),
        (Re("!=|≠"), " khác "), (Re("=="), " bằng "), (Re("="), " bằng "),
        (Re("<"), " nhỏ hơn "), (Re(">"), " lớn hơn "),
        (Re("\\+"), " cộng "), (Re("\\*|×"), " nhân "), (Re("÷"), " chia "),
        (Re("(?<=\\s)%(?=\\s)"), " chia lấy dư "),
        (Re("(?<=[\\p{L}\\p{M}\\p{Nd}_)])\\s*/\\s*(?=[\\p{L}\\p{M}\\p{Nd}_(])"), " chia "),
    ]
    static let r10b = Re("(?:(?<=^)|(?<=[\\s(]))-(?=\\d)")
    static let r12a = Re("\\s+([,.;:!?)])")
    static let r12b = Re("\\(\\s+")
    static let r12c = Re("\\s+")

    // MARK: chuẩn hoá chính
    public static func chuanHoa(_ vanBan: String, _ tuDien: [Muc]?) -> String {
        var t = vanBan
        t = r0a.thayDau(t, "")
        t = r0a2.thayHet(t, ": ")
        t = r0b.thay(t) { m in
            let v = soLaMa(m[1] ?? "")
            return v > 0 ? hoaDau(docSo(String(v))) + ". " : m.toan
        }
        t = haChuHoa(t)
        t = r0d1.thayHet(t, "$1 đến $2")
        t = r0d2.thayHet(t, "$1 đến $2")
        for _ in 0..<3 { t = r1b.thayHet(t, " $1 ") }
        t = r1c.thayHet(t, " trị tuyệt đối của $1 ")
        t = gach(t)
        if let td = tuDien {
            for mu in td { t = mu.mau.thayChu(t, " " + mu.doc + " ") }
        }
        t = r3.thayHet(t, " ô $1 ")
        t = r4.thay(t) { m in
            let d = Int(m[1] ?? "") ?? 0, th = Int(m[2] ?? "") ?? 0
            if d < 1 || d > 31 || th < 1 || th > 12 { return m.toan }
            let s = "ngày " + docSo(String(d)) + " tháng " + (th == 4 ? "tư" : docSo(String(th)))
            if let nam = m[3] { return s + " năm " + docSo(nam) }
            return s
        }
        t = r4b.thayHet(t, "$1 ")
        t = r5.thay(t) { m in m.toan.replacingOccurrences(of: ".", with: "") }
        t = r5b.thayHet(t, "$1 phần trăm")
        t = r6a.thay(t) { m in
            let b = m[2] ?? "0"
            let sau = b.hasPrefix("0") ? docTungSo(b) : docSo(b)
            return docSo(m[1] ?? "0") + " phẩy " + sau
        }
        t = r6b.thay(t) { m in docSo(m[1] ?? "0") + " chấm " + docSo(m[2] ?? "0") }
        t = r8a.thayHet(t, " bình phương ")
        t = r8b.thayHet(t, " lập phương ")
        t = r8c.thayHet(t, " mũ ")
        for (r, s) in toanTu { t = r.thayChu(t, s) }
        t = r10b.thayHet(t, "âm ")
        t = reSo.thay(t) { m in " " + docSo(m.toan) + " " }
        t = r12a.thayHet(t, "$1")
        t = r12b.thayHet(t, "(")
        t = r12c.thayHet(t, " ").gon()
        return t
    }
}
