// Chữ -> âm vị cho VieNeu-TTS v3 Nano — chép sát G2PViet.java (bản Android, vốn chép từ sea-g2p).
// Từ điển g2p.bin (~39 MB) được ánh xạ bộ nhớ (mmap), không chiếm RAM.
import Foundation

public final class G2PViet {

    static let W = "[\\p{L}\\p{M}\\p{Nd}\\p{Pc}]"
    static let RE_TOKEN = Re("(?i)(<en>.*?</en>)|(" + W + "+(?:['’]" + W + "+)*)|([^\\p{L}\\p{M}\\p{Nd}\\p{Pc}\\s])")
    static let RE_TAG_CONTENT = Re("(" + W + "+(?:['’]" + W + "+)*)|([^\\p{L}\\p{M}\\p{Nd}\\p{Pc}\\s])")
    static let RE_TAG_STRIP = Re("(?i)</?en>")
    static let VI_ACCENTS = Set("àáảãạăằắẳẵặâầấẩẫậèéẻẽẹêềếểễệìíỉĩịòóỏõọôồốổỗộơờớởỡợùúủũụưừứửữựỳýỷỹỵđ".unicodeScalars)
    static let VOWELS = Set("aeiouyàáảãạăằắẳẵặâầấẩẫậèéẻẽẹêềếểễệìíỉĩịòóỏõọôồốổỗộơờớởỡợùúủũụưừứửữựỳýỷỹỵ".unicodeScalars)

    private let tep: NSData
    private let p: UnsafePointer<UInt8>
    private let nM: Int, nC: Int, offM: Int, offC: Int
    private let topEn: Set<String>
    private var cacheM: [String: String?] = [:]
    private var cacheC: [String: [String]?] = [:]
    private var cacheSeg: [String: String?] = [:]
    private let khoa = NSRecursiveLock()

    public init(tuDien: URL, tuTiengAnhThongDung: [String]) throws {
        tep = try NSData(contentsOf: tuDien, options: .alwaysMapped)
        let q = tep.bytes.assumingMemoryBound(to: UInt8.self)
        p = q
        guard tep.length > 12, q[0] == 0x56, q[1] == 0x4E, q[2] == 0x47, q[3] == 0x31 else {
            throw LoiTep.hong("Sai định dạng từ điển g2p.bin")
        }
        func doc32(_ o: Int) -> Int {
            Int(Int32(bitPattern: UInt32(q[o]) | UInt32(q[o + 1]) << 8 | UInt32(q[o + 2]) << 16 | UInt32(q[o + 3]) << 24))
        }
        nM = doc32(4)
        nC = doc32(8)
        offM = 12
        offC = 12 + 4 * nM
        topEn = Set(tuTiengAnhThongDung)
    }

    // MARK: từ điển
    @inline(__always) private func i32(_ o: Int) -> Int {
        Int(Int32(bitPattern: UInt32(p[o]) | UInt32(p[o + 1]) << 8 | UInt32(p[o + 2]) << 16 | UInt32(p[o + 3]) << 24))
    }

    private func soSanh(_ pos: Int, _ k: [UInt8]) -> Int {
        var i = 0
        while true {
            let a = Int(p[pos + i])
            let b = i < k.count ? Int(k[i]) : 0
            if a != b { return a - b }
            if a == 0 { return 0 }
            i += 1
        }
    }

    private func docChuoi(_ pos: Int) -> String {
        var e = pos
        while p[e] != 0 { e += 1 }
        return String(decoding: UnsafeBufferPointer(start: p + pos, count: e - pos), as: UTF8.self)
    }

    private func boQua(_ pos0: Int) -> Int {
        var pos = pos0
        while p[pos] != 0 { pos += 1 }
        return pos + 1
    }

    private func tim(_ bangOff: Int, _ n: Int, _ k: [UInt8]) -> Int {
        var lo = 0, hi = n - 1
        while lo <= hi {
            let mid = (lo + hi) >> 1
            let pp = i32(bangOff + 4 * mid)
            let c = soSanh(pp, k)
            if c == 0 { return pp }
            if c < 0 { lo = mid + 1 } else { hi = mid - 1 }
        }
        return -1
    }

    func lookupMerged(_ w: String) -> String? {
        khoa.lock(); defer { khoa.unlock() }
        if let v = cacheM[w] { return v }
        let pp = tim(offM, nM, Array(w.utf8))
        let r: String? = pp < 0 ? nil : docChuoi(boQua(pp))
        if cacheM.count > 20000 { cacheM.removeAll() }
        cacheM[w] = .some(r)
        return r
    }

    func lookupCommon(_ w: String) -> [String]? {
        khoa.lock(); defer { khoa.unlock() }
        if let v = cacheC[w] { return v }
        let pp = tim(offC, nC, Array(w.utf8))
        var r: [String]? = nil
        if pp >= 0 {
            let q = boQua(pp)
            r = [docChuoi(q), docChuoi(boQua(q))]
        }
        if cacheC.count > 5000 { cacheC.removeAll() }
        cacheC[w] = .some(r)
        return r
    }

    static func lower(_ s: String) -> String { s.lowercased() }

    static func boEn(_ s: String) -> String { s.replacingOccurrences(of: "<en>", with: "").gon() }

    // MARK: G2P
    final class Token {
        var lang: String, content: String, phone: String?, explicitEn: Bool
        init(_ lang: String, _ content: String, _ phone: String?, _ explicitEn: Bool) {
            self.lang = lang
            self.content = content
            self.phone = phone
            self.explicitEn = explicitEn
        }
    }

    static func hasVowelAndConsonant(_ s: String) -> Bool {
        var v = false, c = false
        for u in s.unicodeScalars {
            let lc = String(u).lowercased()
            if lc.unicodeScalars.count == 1, VOWELS.contains(lc.unicodeScalars.first!) {
                v = true
            } else if laChu(u) {
                c = true
            }
            if v && c { return true }
        }
        return false
    }

    static func mapPunct(_ s: String) -> String? {
        guard s.unicodeScalars.count == 1 else { return nil }
        switch s {
        case ",": return ","
        case ".": return "."
        case "!": return "!"
        case "?": return "?"
        case ";", ":": return ","
        case "…", "‥", "․": return "."
        default: return nil
        }
    }

    func resolveSegmentPhone(_ segment: String, _ lang: String) -> String? {
        let lw = G2PViet.lower(segment)
        if let pp = lookupMerged(lw) { return G2PViet.boEn(pp) }
        if let c = lookupCommon(lw) {
            if lang == "en" && !c[1].isEmpty { return G2PViet.boEn(c[1]) }
            if !c[0].isEmpty { return c[0].gon() }
            return G2PViet.boEn(c[1])
        }
        return nil
    }

    static func dem(_ s: String, _ ch: Character) -> Int { s.filter { $0 == ch }.count }

    struct Duong {
        var cost = 0, top = 0
        var lens: [Int] = []
        var phones: [String] = []
    }

    static func better(_ a: Duong, _ b: Duong) -> Bool {
        if a.cost != b.cost { return a.cost < b.cost }
        if a.top != b.top { return a.top > b.top }
        var i = a.lens.count - 1, j = b.lens.count - 1
        while i >= 0 && j >= 0 {
            let x = a.lens[i], y = b.lens[j]
            if x != y { return x > y }
            i -= 1
            j -= 1
        }
        return a.lens.count < b.lens.count
    }

    func segmentOov(_ word: String, _ lang: String) -> String? {
        let key = word + "_" + lang
        khoa.lock()
        if let v = cacheSeg[key] { khoa.unlock(); return v }
        khoa.unlock()
        let JUNK = 4
        let cps = Array(word.unicodeScalars)
        let n = cps.count
        var dp = [Duong?](repeating: nil, count: n + 1)
        dp[0] = Duong()
        for i in 0..<n {
            guard let base = dp[i] else { continue }
            for j in (i + 1)...n {
                var sv = String.UnicodeScalarView()
                sv.append(contentsOf: cps[i..<j])
                let seg = String(sv)
                let segLen = j - i
                var phone: String? = nil
                var cost = 1
                if G2PViet.hasVowelAndConsonant(seg), let pp = resolveSegmentPhone(seg, lang) {
                    let primary = G2PViet.dem(pp, "ˈ")
                    let total = primary + G2PViet.dem(pp, "ˌ")
                    if (segLen <= 4 && total >= 2) || primary >= 2 { cost = JUNK + segLen }
                    phone = pp
                }
                if phone == nil && segLen <= 3 {
                    let sp = charFallback(seg, lang)
                    if !sp.gon().isEmpty {
                        phone = sp
                        cost = JUNK + segLen
                    }
                }
                guard let ph = phone else { continue }
                var cand = base
                cand.cost += cost
                if topEn.contains(seg) { cand.top += 1 }
                cand.lens.append(segLen)
                cand.phones.append(ph)
                if dp[j] == nil || G2PViet.better(cand, dp[j]!) { dp[j] = cand }
            }
        }
        let r = dp[n].map { $0.phones.joined(separator: " ") }
        khoa.lock()
        if cacheSeg.count > 5000 { cacheSeg.removeAll() }
        cacheSeg[key] = .some(r)
        khoa.unlock()
        return r
    }

    func charFallback(_ content: String, _ lang: String) -> String {
        var sb = ""
        for u in content.unicodeScalars {
            let cl = String(u).lowercased()
            if let m = lookupMerged(cl) {
                sb += G2PViet.boEn(m)
                continue
            }
            if let c = lookupCommon(cl) {
                let pp = (lang == "en" && !c[1].isEmpty) ? c[1] : (!c[0].isEmpty ? c[0] : c[1])
                sb += G2PViet.boEn(pp)
            } else {
                sb += cl
            }
        }
        return sb
    }

    public func phonemize(_ text0: String) -> String {
        let text = text0.replacingOccurrences(of: "’", with: "'").replacingOccurrences(of: "‘", with: "'")
        var tokens: [Token] = []
        let ns = text as NSString
        for mm in G2PViet.RE_TOKEN.cacKhop(text) {
            let m = Khop(mm, ns)
            if let g1 = m[1] {
                let content = G2PViet.RE_TAG_STRIP.thayHet(g1, "").gon()
                let cns = content as NSString
                for sm0 in G2PViet.RE_TAG_CONTENT.cacKhop(content) {
                    let sm = Khop(sm0, cns)
                    if let word = sm[1] {
                        let lw = G2PViet.lower(word)
                        var pv: String? = nil
                        if let pp = lookupMerged(lw) {
                            pv = G2PViet.boEn(pp)
                        } else if let c = lookupCommon(lw), !c[1].isEmpty {
                            pv = G2PViet.boEn(c[1])
                        }
                        tokens.append(Token("en", word, pv, true))
                    } else {
                        let g = sm[2] ?? ""
                        tokens.append(Token("punct", g, g, true))
                    }
                }
            } else if let word = m[2] {
                let lw = G2PViet.lower(word)
                if let pp = lookupMerged(lw) {
                    tokens.append(Token(pp.contains("<en>") ? "en" : "vi", word, G2PViet.boEn(pp), false))
                } else if let c = lookupCommon(lw) {
                    tokens.append(Token("common", word, "\u{1F}" + c[0].gon() + "\u{1F}" + G2PViet.boEn(c[1]) + "\u{1F}", false))
                } else {
                    let acc = lw.unicodeScalars.contains { G2PViet.VI_ACCENTS.contains($0) }
                    tokens.append(Token(acc ? "vi" : "en", word, nil, false))
                }
            } else {
                let g = m[3] ?? ""
                tokens.append(Token("punct", g, g, false))
            }
        }
        propagate(tokens)
        var res: [String] = []
        for t in tokens {
            if t.lang == "punct" {
                if let pp = G2PViet.mapPunct(t.content) { res.append(pp) }
                continue
            }
            var phone: String
            if let pp = t.phone {
                let u = Array(pp.unicodeScalars)
                if u.count >= 2 && u[0] == "\u{1F}" && u[u.count - 1] == "\u{1F}" {
                    let inner = Array(u[1..<(u.count - 1)])
                    let sep = inner.firstIndex(of: "\u{1F}") ?? inner.count
                    func s(_ a: ArraySlice<Unicode.Scalar>) -> String {
                        var v = String.UnicodeScalarView(); v.append(contentsOf: a); return String(v)
                    }
                    if t.lang == "en" {
                        var v = sep + 1 <= inner.count ? s(inner[(sep + 1)...]) : ""
                        if G2PViet.lower(t.content) == "a" && !t.explicitEn { v = "ɐ" }
                        phone = v
                    } else {
                        phone = s(inner[..<sep])
                    }
                } else {
                    phone = pp
                    if t.lang == "en" && G2PViet.lower(t.content) == "a" && !t.explicitEn { phone = "ɐ" }
                }
            } else {
                let lw = G2PViet.lower(t.content)
                phone = segmentOov(lw, t.lang) ?? charFallback(t.content, t.lang)
            }
            res.append(phone.gon())
        }
        var j = res.joined(separator: " ")
        for (a, b) in [(" .", "."), (" ,", ","), (" !", "!"), (" ?", "?"), (" ;", ";"), (" :", ":")] {
            j = j.replacingOccurrences(of: a, with: b)
        }
        while j.contains("..") { j = j.replacingOccurrences(of: "..", with: ".") }
        while j.contains(",,") { j = j.replacingOccurrences(of: ",,", with: ",") }
        return j
    }

    static func stopPunct(_ t: Token) -> Bool {
        t.content.utf16.count == 1 && ".!?;:()[]{}".contains(t.content)
    }

    func propagate(_ tokens: [Token]) {
        let n = tokens.count
        var def = "en"
        for t in tokens where t.lang == "vi" { def = "vi" }
        var i = 0
        while i < n {
            if tokens[i].lang != "common" {
                i += 1
                continue
            }
            let start = i
            while i < n && tokens[i].lang == "common" { i += 1 }
            let end = i - 1
            var la: String? = nil, ra: String? = nil
            var ld = 999, rd = 999, d = 0
            var l = start - 1
            while l >= 0 {
                let t = tokens[l]
                if G2PViet.stopPunct(t) { break }
                if t.lang == "punct" { l -= 1; continue }
                d += 1
                if t.lang == "vi" || t.lang == "en" {
                    la = t.lang
                    ld = d
                    break
                }
                l -= 1
            }
            d = 0
            var r = end + 1
            while r < n {
                let t = tokens[r]
                if G2PViet.stopPunct(t) { break }
                if t.lang == "punct" { r += 1; continue }
                d += 1
                if t.lang == "vi" || t.lang == "en" {
                    ra = t.lang
                    rd = d
                    break
                }
                r += 1
            }
            var fin: String
            if let la = la, let ra = ra {
                if rd < ld {
                    fin = ra
                } else if ld < rd {
                    fin = la
                } else {
                    var bare = true
                    for k in start...end where tokens[k].content.unicodeScalars.count != 1 { bare = false }
                    fin = (!bare && (la == "en" || ra == "en")) ? "en" : ra
                }
            } else if let la = la {
                fin = la
            } else if let ra = ra {
                fin = ra
            } else {
                fin = def
            }
            for k in start...end { tokens[k].lang = fin }
        }
    }

    // MARK: chuẩn hoá nhẹ + punc_norm
    static let RE_PUNCT_RUN = Re("[.,!?;:](?:[ \\t]*[.,!?;:])+")
    static let RE_SENTENCE_DOT = Re("\\.(\\s+|$)")

    static func hang(_ c: Character) -> Int { c == "?" ? 3 : c == "!" ? 2 : c == "." ? 1 : 0 }

    static func collapsePunctRuns(_ text: String) -> String {
        RE_PUNCT_RUN.thay(text) { m in
            var best: Character = " "
            var first = true
            for c in m.toan where !(c == " " || c == "\t") {
                if first || hang(c) > hang(best) { best = c }
                first = false
            }
            return String(best)
        }
    }

    static let n1 = Re("[\"“”«»„]")
    static let n2 = Re("[()\\[\\]{}]")
    static let n3 = Re("[;:]")
    static let n4 = Re("[…‥]")
    static let n5 = Re("(?<=\\s|^)[-–—]+(?=\\s|$)")
    static let n6 = Re("&")
    static let n7 = Re("[^\\p{L}\\p{M}\\p{Nd}\\s.,!?'_\u{E000}\u{E001}-]")
    static let n8a = Re("\u{E000}\\s*")
    static let n8b = Re("\\s*\u{E001}")
    static let n9 = Re("(?<=\\p{L})[-_](?=\\p{L})")
    static let n10 = Re("\\s+")
    static let n11 = Re("^[,.\\s]+")
    static let n12 = Re("\\s+([,.!?])")

    public static func chuanHoaNhe(_ t0: String) -> String {
        var t = t0.nfc
        t = t.replacingOccurrences(of: "’", with: "'").replacingOccurrences(of: "‘", with: "'")
        t = n1.thayHet(t, " ")
        t = n2.thayHet(t, ",")
        t = n3.thayHet(t, ",")
        t = n4.thayHet(t, ".")
        t = n5.thayHet(t, ",")
        t = n6.thayHet(t, " và ")
        t = n7.thayHet(t, " ")
        t = n8a.thayHet(t, "\u{E000}")
        t = n8b.thayHet(t, "\u{E001}")
        t = n9.thayHet(t, " ")
        t = n10.thayHet(t, " ").gon()
        t = n11.thayHet(t, "")
        t = n12.thayHet(t, "$1")
        t = collapsePunctRuns(t)
        return lower(t)
    }

    static func coChuSo(_ w: String) -> Bool { w.unicodeScalars.contains { laChuHoacSo($0) } }

    static let reKT = Re("\\s+")

    static func soTu(_ text: String) -> Int {
        reKT.tach(text.gon()).filter { !$0.isEmpty && coChuSo($0) }.count
    }

    static func cuoiCau(_ c: Character) -> Bool { c == "," || c == "." || c == "!" || c == "?" }

    static func dauCuoi(_ c: Character) -> Bool {
        ",.!?;:…‥․".contains(c)
    }

    static func softenShortSegments(_ text: String) -> String {
        let ns = text as NSString
        let ds = RE_SENTENCE_DOT.cacKhop(text)
        if ds.isEmpty { return text }
        var sb = ""
        var last = 0
        for m in ds {
            let st = m.range.location, en = m.range.location + m.range.length
            let seg = ns.substring(with: NSRange(location: last, length: st - last))
            let ws = ns.substring(with: NSRange(location: st + 1, length: en - st - 1))
            let con = ns.substring(from: en)
            let hasMore = con.unicodeScalars.contains { laChuHoacSo($0) }
            sb += seg
            let wc = soTu(seg)
            sb += (hasMore && wc >= 1 && wc <= 2) ? "," : "."
            sb += ws
            last = en
        }
        sb += ns.substring(from: last)
        return sb
    }

    public static func puncNorm(_ text: String) -> String {
        var tr = text.catPhai()
        if tr.isEmpty { return tr }
        tr = softenShortSegments(tr).catPhai()
        if soTu(tr) <= 4 {
            var s = tr
            while let c = s.last, dauCuoi(c) || c.isWhitespace { s.removeLast() }
            if s.isEmpty { return "." }
            return s + "."
        }
        return cuoiCau(tr.last!) ? tr : tr + "."
    }

    // MARK: viết tắt, chữ cái, email, thương hiệu
    private var tenChu: [String: String] = [:]
    private var vietTat: [String: [String]] = [:]
    private var thuongHieu: [String: String] = [:]
    private var reThuongHieu: Re? = nil

    public func napVietTat(_ dong: [String]) {
        var khoaTH: [String] = []
        for l in dong {
            let pp = l.components(separatedBy: "\t")
            if pp.count < 3 { continue }
            if pp[0] == "CHU" {
                tenChu[pp[1]] = pp[2]
            } else if pp[0] == "BRAND" {
                thuongHieu[pp[1]] = pp[2]
                khoaTH.append(pp[1])
            } else if vietTat[pp[1]] == nil {
                vietTat[pp[1]] = [pp[0], pp[2]]
            }
        }
        khoaTH.sort { $0.dai16 > $1.dai16 }
        let mau = khoaTH.map { k in
            k.components(separatedBy: " ").map { NSRegularExpression.escapedPattern(for: $0) }.joined(separator: "\\s+")
        }.joined(separator: "|")
        if !mau.isEmpty {
            reThuongHieu = Re("(?i)(?<![\\p{L}\\p{Nd}])(" + mau + ")(?![\\p{L}\\p{Nd}])")
        }
    }

    static let RE_EMAIL = Re("([A-Za-z0-9._%+-]+)@([A-Za-z0-9-]+(?:\\.[A-Za-z0-9-]+)+)")
    static let RE_CHAM_GIUA = Re("(?<=[\\p{L}\\p{Nd}])\\.(?=[\\p{L}])")
    static let RE_TU = Re("(?<![\\p{L}\\p{M}\\p{Nd}_])[\\p{L}\\p{M}\\p{Nd}_]+(?:\\.[\\p{Lu}]+)*(?![\\p{L}\\p{M}\\p{Nd}_])")
    static let RE_CHU_DON = Re("(?<![\\p{L}\\p{M}\\p{Nd}_'’])([a-zA-Z])(?!['’]?[\\p{L}\\p{M}\\p{Nd}_])(\\.?)")
    static let MO = "\u{E000}", DONG = "\u{E001}"
    static let RE_KHONG_NGUYEN_AM = Re("(?<=chấm )[b-df-hj-np-tv-xzB-DF-HJ-NP-TV-XZ]{2,5}(?![\\p{L}\\p{M}\\p{Nd}_'’])")
    static let reKhongChu = Re("[^\\p{L}]")
    static let reCamel1 = Re("(?<=\\p{Ll})(?=\\p{Lu})")
    static let reCamel2 = Re("(?<=\\p{Lu})(?=\\p{Lu}\\p{Ll})")
    static let reTachEn = Re("(?=\u{E000})|(?<=\u{E001})")
    static let reNhieuKT = Re("\\s+")

    static func themEn(_ s: String) -> String { " " + MO + s + DONG + " " }

    func ten(_ u: Unicode.Scalar) -> String {
        let cl = String(u).lowercased()
        if laSo(u) { return ChuanHoa.docSo(cl) }
        return tenChu[cl] ?? cl
    }

    func danhVanViet(_ w: String) -> String {
        w.unicodeScalars.filter { laChuHoacSo($0) }.map { ten($0) }.joined(separator: " ")
    }

    static func danhVanAnh(_ w: String) -> String {
        w.unicodeScalars.filter { laChuHoacSo($0) }.map { String($0).lowercased() }.joined(separator: " ")
    }

    func laTuViet(_ lw: String) -> Bool {
        if let pp = lookupMerged(lw) { return !pp.contains("<en>") }
        if let c = lookupCommon(lw) { return !c[0].isEmpty }
        return false
    }

    static func coChuThuong(_ w: String) -> Bool { w.unicodeScalars.contains { laThuongJ($0) } }
    static func coChuHoa(_ w: String) -> Bool { w.unicodeScalars.contains { laHoaJ($0) } }
    static func coSo(_ w: String) -> Bool { w.unicodeScalars.contains { laSo($0) } }

    func docTuHoa(_ w: String) -> String? {
        if let b = vietTat[w] {
            if b[0] == "EXPAND" || b[0] == "FIXED" {
                return " " + b[1].replacingOccurrences(of: "<en>", with: G2PViet.MO).replacingOccurrences(of: "</en>", with: G2PViet.DONG) + " "
            }
            if b[0] == "WORDEN" { return G2PViet.themEn(G2PViet.lower(w)) }
            if b[0] == "LETEN" { return G2PViet.themEn(G2PViet.danhVanAnh(w)) }
            if b[0] == "LETVI" { return " " + danhVanViet(w) + " " }
        }
        if !G2PViet.coChuHoa(w) || G2PViet.coChuThuong(w) { return nil }
        if w.unicodeScalars.count < 2 { return nil }
        if !G2PViet.coSo(w) && laTuViet(G2PViet.lower(w)) { return G2PViet.lower(w) }
        return " " + danhVanViet(w) + " "
    }

    func tienXuLy(_ t0: String) -> String {
        var t = t0.nfc
        t = G2PViet.RE_EMAIL.thay(t) { m in
            " " + (m[1] ?? "").replacingOccurrences(of: ".", with: " chấm ") + " a còng "
                + (m[2] ?? "").replacingOccurrences(of: ".", with: " chấm ") + " "
        }
        if let re = reThuongHieu {
            t = re.thay(t) { m in
                let k = G2PViet.reNhieuKT.thayHet(G2PViet.lower(m[1] ?? ""), " ")
                return self.thuongHieu[k] ?? (m[1] ?? "")
            }
        }
        let chiChu = G2PViet.reKhongChu.thayHet(t, "")
        let caCauHoa = !G2PViet.coChuThuong(chiChu) && chiChu.dai16 > 6
        t = G2PViet.RE_TU.thay(t) { m in
            let w = m.toan
            var r: String? = nil
            if let b = self.vietTat[w], b[0] == "EXPAND" || b[0] == "FIXED" {
                r = self.docTuHoa(w)
            } else if !caCauHoa {
                let tach = G2PViet.reCamel2.thayHet(G2PViet.reCamel1.thayHet(w, " "), " ")
                if tach != w && !G2PViet.coSo(w) {
                    var o = ""
                    for phan in Re(" ").tach(tach) {
                        o += " " + (self.docTuHoa(phan) ?? phan)
                    }
                    r = o
                } else {
                    r = self.docTuHoa(w)
                }
            }
            return r ?? w
        }
        t = G2PViet.RE_CHAM_GIUA.thayHet(t, " chấm ")
        t = G2PViet.RE_KHONG_NGUYEN_AM.thay(t) { m in " " + self.danhVanViet(m.toan) + " " }
        var o = ""
        for phan in G2PViet.reTachEn.tach(t) {
            if phan.hasPrefix(G2PViet.MO) {
                o += phan
                continue
            }
            let lenCat = phan.catPhai().dai16
            o += G2PViet.RE_CHU_DON.thay(phan) { m in
                let g1 = m[1] ?? ""
                let dot = m[2] ?? ""
                guard let n = self.tenChu[G2PViet.lower(g1)] else { return m.toan }
                let cuoi = m.ketThuc >= lenCat
                let hoa = g1.unicodeScalars.first.map { laHoaJ($0) } ?? false
                return (hoa && dot == "." && !cuoi) ? " " + n + " " : " " + n + dot + " "
            }
        }
        return o
    }

    /// Một đoạn văn bản (đã qua ChuanHoa) -> chuỗi âm vị đưa vào mô hình.
    public func amVi(_ doan: String) -> String {
        var t = G2PViet.chuanHoaNhe(tienXuLy(doan))
        t = G2PViet.puncNorm(t)
        t = t.replacingOccurrences(of: G2PViet.MO, with: "<en>").replacingOccurrences(of: G2PViet.DONG, with: "</en>")
        return phonemize(t)
    }

    /// Dạng chữ sau chuẩn hoá (để xem trước).
    public func vanBanChuan(_ doan: String) -> String {
        G2PViet.puncNorm(G2PViet.chuanHoaNhe(tienXuLy(doan)))
            .replacingOccurrences(of: G2PViet.MO, with: "<en>").replacingOccurrences(of: G2PViet.DONG, with: "</en>")
    }
}
