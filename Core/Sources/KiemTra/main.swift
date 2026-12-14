// Kiểm tra trên máy Mac (GitHub Actions):
//   kiemtra g2p <thư mục tài nguyên> <g2p_cases.tsv>     — so với bản Java (Android) từng kí tự
//   kiemtra tts <thư mục mô hình> <thư mục tài nguyên> <thư mục ra>  — đọc thử thật bằng VieNeu Nano
import CodeplusCore
import Foundation

let a = CommandLine.arguments
guard a.count >= 2 else {
    print("cách dùng: kiemtra g2p|tts …")
    exit(2)
}

func docDong(_ p: String) -> [String] {
    ((try? String(contentsOfFile: p, encoding: .utf8)) ?? "").components(separatedBy: .newlines).filter { !$0.isEmpty }
}

if a[1] == "g2p" {
    let r = URL(fileURLWithPath: a[2])
    let g = try G2PViet(tuDien: r.appendingPathComponent("g2p.bin"), tuTiengAnhThongDung: docDong(r.appendingPathComponent("top_en.txt").path))
    g.napVietTat(docDong(r.appendingPathComponent("viet_tat.txt").path))
    var sai = 0, saiCH = 0, tong = 0
    let bd = Date()
    for l in docDong(a[3]) {
        let p = l.components(separatedBy: "\t")
        guard p.count == 3 else { continue }
        tong += 1
        let ch = ChuanHoa.chuanHoa(p[0], nil)
        if ch != p[1] {
            saiCH += 1
            if saiCH <= 25 { print("✗ CHUẨN HOÁ\n  vào: \(p[0])\n  java: \(p[1])\n  swift: \(ch)") }
        }
        let av = g.amVi(p[1])
        if av != p[2] {
            sai += 1
            if sai <= 25 { print("✗ ÂM VỊ\n  vào: \(p[1])\n  java: \(p[2])\n  swift: \(av)") }
        }
    }
    print(String(format: "Tổng %d câu · sai chuẩn hoá %d · sai âm vị %d · %.2f s", tong, saiCH, sai, Date().timeIntervalSince(bd)))
    exit(sai == 0 && saiCH == 0 ? 0 : 1)
}

if a[1] == "tts" {
    let d = URL(fileURLWithPath: a[2]), r = URL(fileURLWithPath: a[3]), ra = URL(fileURLWithPath: a[4])
    try FileManager.default.createDirectory(at: ra, withIntermediateDirectories: true)
    var bd = Date()
    let nano = try VieNeuNano(thuMucMoHinh: d, thuMucTaiNguyen: r)
    print(String(format: "Nạp mô hình: %.1f s · %d giọng", Date().timeIntervalSince(bd), nano.dsGiong.count))
    nano.ts.hat = 7
    let dc = DongCo(nano)
    let vb = """
    ## Mở đầu
    Xin chào các em, hôm nay chúng ta học thuật toán Dijkstra trên đồ thị có trọng số không âm.
    Độ phức tạp là O(m log n), với n ≤ 10^5 đỉnh. Ngày 12/12/2026, đội tuyển đạt 3 giải.
    ## Cài đặt
    Ta dùng priority_queue trong C++ để lấy đỉnh gần nhất. Hẹn gặp lại các em ở bài sau nhé!
    """
    var cd = CaiDatXuat()
    for (i, g) in nano.dsGiong.prefix(2).enumerated() {
        nano.giong = g
        bd = Date()
        let kq = try dc.tao(vb, cd, tenTep: "thu_\(i)", thuMucRa: ra, thuMucTam: ra,
                            baoCao: { x, n, s in if x == n || x == 1 { print("  " + s) } }, huy: { false })
        let t = Date().timeIntervalSince(bd)
        print(String(format: "%@: %.1f s âm thanh trong %.1f s (RTF %.2f) → %@", g.ten, kq.giay, t, t / kq.giay, kq.tep.lastPathComponent))
    }
    cd.dinhDang = "wav"
    nano.giong = nano.dsGiong[0]
    _ = try dc.tao(vb, cd, tenTep: "thu_wav", thuMucRa: ra, thuMucTam: ra, baoCao: { _, _, _ in }, huy: { false })
    print("Âm vị mẫu: " + nano.amVi(ChuanHoa.chuanHoa("Độ phức tạp là O(m log n).", nil)))
    exit(0)
}
