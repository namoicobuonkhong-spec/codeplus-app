// Trạng thái của app: mô hình, cài đặt (tự lưu), tạo thuyết minh, danh sách tệp đã tạo.
import AVFoundation
import CodeplusCore
import SwiftUI
import UIKit

struct CaiDatApp: Codable, Equatable {
    var xuat = CaiDatXuat()
    var nano = ThongSoNano()
    var giong = ""
}

struct TepDaTao: Identifiable, Hashable {
    var id: URL { url }
    let url: URL
    let ngay: Date
    let dungLuong: Int64
    var ten: String { url.lastPathComponent }
}

@MainActor
final class UngDung: ObservableObject {
    // văn bản
    @Published var vanBan: String = UserDefaults.standard.string(forKey: "van_ban") ?? UngDung.VAN_BAN_MAU {
        didSet { UserDefaults.standard.set(vanBan, forKey: "van_ban") }
    }
    @Published var cd: CaiDatApp = UngDung.docCaiDat() {
        didSet {
            if let d = try? JSONEncoder().encode(cd) { UserDefaults.standard.set(d, forKey: "cai_dat") }
            nano?.ts = cd.nano
        }
    }
    // mô hình
    @Published var daTaiMoHinh = VieNeuNano.daTai(UngDung.thuMucMoHinh)
    @Published var dangTai = false
    @Published var tienDoTai: Double = 0
    @Published var moTaTai = ""
    @Published var dangNap = false
    @Published var nano: VieNeuNano?
    @Published var dsGiong: [Giong] = []
    // tạo
    @Published var dangTao = false
    @Published var tienDo: Double = 0
    @Published var moTaTienDo = ""
    @Published var ketQua: KetQua?
    @Published var thongBao: String?
    @Published var dangNghe = false
    @Published var dsTep: [TepDaTao] = []

    private let coHuy = CoHuy()
    private var taiTask: Task<Void, Never>?
    private var nguoiPhat: AVAudioPlayer?

    static let VAN_BAN_MAU = """
    ## Mở đầu
    Xin chào các em, chào mừng các em đến với kênh codeplus.vn.
    Hôm nay chúng ta học thuật toán Dijkstra, độ phức tạp O(m log n).

    ## Ý tưởng
    Mỗi bước, ta lấy đỉnh gần nhất chưa xét [nghỉ 0.5] rồi cập nhật các đỉnh kề.
    """

    // MARK: thư mục
    nonisolated static var thuMucTaiLieu: URL { FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0] }
    nonisolated static var thuMucHoTro: URL {
        let u = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }
    nonisolated static var thuMucMoHinh: URL { thuMucHoTro.appendingPathComponent("vieneu_nano", isDirectory: true) }
    nonisolated static var thuMucGiongThem: URL { thuMucHoTro.appendingPathComponent("giong_them", isDirectory: true) }
    nonisolated static var thuMucKetQua: URL { thuMucTaiLieu.appendingPathComponent("Thuyet minh", isDirectory: true) }
    nonisolated static var thuMucTaiNguyen: URL { Bundle.main.resourceURL!.appendingPathComponent("nano", isDirectory: true) }
    nonisolated static var thuMucTam: URL { FileManager.default.temporaryDirectory }

    static func docCaiDat() -> CaiDatApp {
        if let d = UserDefaults.standard.data(forKey: "cai_dat"), let c = try? JSONDecoder().decode(CaiDatApp.self, from: d) { return c }
        return CaiDatApp()
    }

    init() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        lamMoiDsTep()
        if daTaiMoHinh { napMoHinh() }
    }

    var dungLuongMoHinh: Int64 {
        let ds = (try? FileManager.default.contentsOfDirectory(at: UngDung.thuMucMoHinh, includingPropertiesForKeys: [.fileSizeKey])) ?? []
        return ds.reduce(0) { $0 + Int64((try? $1.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) }
    }

    // MARK: mô hình
    func taiMoHinh() {
        guard !dangTai else { return }
        dangTai = true
        thongBao = nil
        UIApplication.shared.isIdleTimerDisabled = true
        taiTask = Task {
            do {
                try await TaiVe().taiMoHinh(vao: UngDung.thuMucMoHinh) { ten, i, n, a, b in
                    Task { @MainActor in
                        let phan = b > 0 ? Double(a) / Double(b) : 0
                        self.tienDoTai = (Double(i) + phan) / Double(n)
                        self.moTaTai = "Tệp \(i + 1)/\(n): \(ten) · " + UngDung.mb(a) + (b > 0 ? " / " + UngDung.mb(b) : "")
                    }
                }
                daTaiMoHinh = VieNeuNano.daTai(UngDung.thuMucMoHinh)
                moTaTai = "Đã tải xong mô hình."
                napMoHinh()
            } catch is CancellationError {
                moTaTai = "Đã dừng tải — bấm Tải để tải tiếp."
            } catch {
                thongBao = "Không tải được mô hình: \(error.localizedDescription). Kiểm tra mạng rồi bấm Tải lại (tải tiếp phần còn thiếu)."
            }
            dangTai = false
            UIApplication.shared.isIdleTimerDisabled = false
        }
    }

    func dungTai() { taiTask?.cancel() }

    func xoaMoHinh() {
        nano = nil
        try? FileManager.default.removeItem(at: UngDung.thuMucMoHinh)
        daTaiMoHinh = false
        tienDoTai = 0
        moTaTai = ""
    }

    func napMoHinh() {
        guard nano == nil, !dangNap else { return }
        dangNap = true
        let ts = cd.nano
        let giongThem = (try? FileManager.default.contentsOfDirectory(at: UngDung.thuMucGiongThem, includingPropertiesForKeys: nil)) ?? []
        Task.detached(priority: .userInitiated) {
            do {
                let n = try VieNeuNano(thuMucMoHinh: UngDung.thuMucMoHinh, thuMucTaiNguyen: UngDung.thuMucTaiNguyen,
                                       giongThem: giongThem, luong: ts.luong)
                n.ts = ts
                await MainActor.run {
                    if let g = n.dsGiong.first(where: { $0.ten == self.cd.giong }) { n.giong = g }
                    self.nano = n
                    self.dsGiong = n.dsGiong
                    if self.cd.giong.isEmpty { self.cd.giong = n.giong.ten }
                    self.dangNap = false
                }
            } catch {
                await MainActor.run {
                    self.dangNap = false
                    self.thongBao = "Không nạp được mô hình: \(error.localizedDescription). Thử xoá mô hình và tải lại."
                }
            }
        }
    }

    func chonGiong(_ ten: String) {
        cd.giong = ten
        if let n = nano, let g = n.dsGiong.first(where: { $0.ten == ten }) { n.giong = g }
    }

    func nhapGiong(_ url: URL) {
        let mo = url.startAccessingSecurityScopedResource()
        defer { if mo { url.stopAccessingSecurityScopedResource() } }
        do {
            let du = try Data(contentsOf: url)
            var tam: [Giong] = []
            let n = try VieNeuNano.napGiong(du, vao: &tam)
            try FileManager.default.createDirectory(at: UngDung.thuMucGiongThem, withIntermediateDirectories: true)
            try du.write(to: UngDung.thuMucGiongThem.appendingPathComponent("\(Int(Date().timeIntervalSince1970)).bin"))
            if let nn = nano { _ = try nn.themGiong(du); dsGiong = nn.dsGiong }
            thongBao = "Đã thêm \(n) giọng."
        } catch {
            thongBao = "Không nhập được tệp giọng: \(error.localizedDescription)"
        }
    }

    func xoaGiongThem() {
        try? FileManager.default.removeItem(at: UngDung.thuMucGiongThem)
        nano = nil
        napMoHinh()
    }

    // MARK: văn bản
    func nhapTep(_ url: URL) {
        let mo = url.startAccessingSecurityScopedResource()
        defer { if mo { url.stopAccessingSecurityScopedResource() } }
        do {
            vanBan = try KichBan.docTep(url)
            thongBao = "Đã nhập \(url.lastPathComponent)."
        } catch {
            thongBao = "Không đọc được tệp: \(error.localizedDescription)"
        }
    }

    var thongKe: String {
        guard let n = nano else { return "\(vanBan.count) kí tự" }
        let ds = DongCo(n).tachMuc(vanBan, cd.xuat)
        let so = KichBan.soCau(ds)
        let phut = Double(vanBan.count) / 850.0 / cd.xuat.tocDo
        return "\(so) khúc đọc · ~\(String(format: "%.1f", phut)) phút âm thanh"
    }

    // MARK: nghe thử & tạo
    func ngheThu() {
        guard let n = nano, !dangNghe else { return }
        let cau = vanBan.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }
            .first { !$0.isEmpty && !$0.hasPrefix("##") && !$0.hasPrefix("//") } ?? "Xin chào các em."
        dangNghe = true
        let x = cd.xuat
        Task.detached(priority: .userInitiated) {
            do {
                let u = try DongCo(n).ngheThu(String(cau.prefix(220)), x, UngDung.thuMucTam)
                await MainActor.run {
                    self.phat(u)
                    self.dangNghe = false
                }
            } catch {
                await MainActor.run {
                    self.dangNghe = false
                    self.thongBao = "Lỗi khi đọc thử: \(error.localizedDescription)"
                }
            }
        }
    }

    func phat(_ u: URL) {
        nguoiPhat?.stop()
        nguoiPhat = try? AVAudioPlayer(contentsOf: u)
        nguoiPhat?.play()
    }

    func dungPhat() { nguoiPhat?.stop() }

    func taoFile() {
        guard let n = nano, !dangTao else { return }
        dangTao = true
        coHuy.dat(false)
        tienDo = 0
        ketQua = nil
        moTaTienDo = "Đang chuẩn bị…"
        UIApplication.shared.isIdleTimerDisabled = true
        let vb = vanBan, x = cd.xuat, co = coHuy
        let f = DateFormatter()
        f.dateFormat = "yyyyMMdd_HHmmss"
        let ten = "thuyet_minh_" + f.string(from: Date())
        let nen = UIApplication.shared.beginBackgroundTask(withName: "tao") {}
        Task.detached(priority: .userInitiated) {
            do {
                let kq = try DongCo(n).tao(vb, x, tenTep: ten, thuMucRa: UngDung.thuMucKetQua, thuMucTam: UngDung.thuMucTam,
                                           baoCao: { a, b, s in
                                               Task { @MainActor in
                                                   self.tienDo = Double(a) / Double(max(1, b))
                                                   self.moTaTienDo = s
                                               }
                                           }, huy: { co.lay() })
                await MainActor.run {
                    self.ketQua = kq
                    self.moTaTienDo = String(format: "Xong · %@ âm thanh", DongCo.thoiGian(kq.giay))
                    self.tienDo = 1
                }
            } catch is CancellationError {
                await MainActor.run { self.moTaTienDo = "Đã dừng." }
            } catch {
                await MainActor.run { self.thongBao = "Lỗi khi tạo: \(error.localizedDescription)" }
            }
            await MainActor.run {
                self.dangTao = false
                UIApplication.shared.isIdleTimerDisabled = false
                UIApplication.shared.endBackgroundTask(nen)
                self.lamMoiDsTep()
            }
        }
    }

    func dungTao() { coHuy.dat(true) }

    // MARK: tệp đã tạo
    func lamMoiDsTep() {
        let d = UngDung.thuMucKetQua
        let ds = (try? FileManager.default.contentsOfDirectory(at: d, includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey])) ?? []
        dsTep = ds.filter { ["m4a", "wav", "srt"].contains($0.pathExtension.lowercased()) }.map { u in
            let v = try? u.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
            return TepDaTao(url: u, ngay: v?.contentModificationDate ?? Date(), dungLuong: Int64(v?.fileSize ?? 0))
        }.sorted { $0.ngay > $1.ngay }
    }

    func xoa(_ t: TepDaTao) {
        try? FileManager.default.removeItem(at: t.url)
        lamMoiDsTep()
    }

    static func mb(_ b: Int64) -> String { String(format: "%.1f MB", Double(b) / 1_048_576) }
}

final class CoHuy: @unchecked Sendable {
    private var v = false
    private let k = NSLock()
    func dat(_ x: Bool) { k.lock(); v = x; k.unlock() }
    func lay() -> Bool { k.lock(); defer { k.unlock() }; return v }
}
