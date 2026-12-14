// Giao diện SwiftUI: Thuyết minh · Giọng & âm thanh · Tệp đã tạo · Mô hình.
import CodeplusCore
import SwiftUI
import UniformTypeIdentifiers

extension Color {
    static let xanh = Color(red: 0.02, green: 0.59, blue: 0.41)
    static let xanhDam = Color(red: 0.02, green: 0.47, blue: 0.34)
    static let xanhNhat = Color(red: 0.93, green: 0.99, blue: 0.96)
}

@main
struct CodeplusAudioApp: App {
    @StateObject private var ud = UngDung()

    var body: some Scene {
        WindowGroup {
            ManHinhChinh()
                .environmentObject(ud)
                .tint(.xanh)
        }
    }
}

struct ManHinhChinh: View {
    @EnvironmentObject var ud: UngDung
    @State private var the = 0

    var body: some View {
        TabView(selection: $the) {
            TheThuyetMinh().tabItem { Label("Thuyết minh", systemImage: "waveform") }.tag(0)
            TheCaiDat().tabItem { Label("Giọng & âm", systemImage: "slider.horizontal.3") }.tag(1)
            TheTep().tabItem { Label("Đã tạo", systemImage: "folder") }.tag(2)
            TheMoHinh().tabItem { Label("Mô hình", systemImage: "cpu") }.tag(3)
        }
        .onAppear { if !ud.daTaiMoHinh { the = 3 } }
        .alert("codeplus audio", isPresented: Binding(get: { ud.thongBao != nil }, set: { if !$0 { ud.thongBao = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(ud.thongBao ?? "")
        }
    }
}

// MARK: - Thuyết minh
struct TheThuyetMinh: View {
    @EnvironmentObject var ud: UngDung
    @State private var nhap = false
    @FocusState private var dangGo: Bool

    static let kieuTep: [UTType] = [.plainText, .text, UTType(filenameExtension: "docx") ?? .data,
                                    UTType(filenameExtension: "srt") ?? .data, UTType(filenameExtension: "md") ?? .text]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    DauTrang()
                    if !ud.daTaiMoHinh {
                        TheCanhBao(chu: "Chưa có mô hình giọng đọc. Vào thẻ **Mô hình** để tải một lần (khoảng vài trăm MB, cần Wi-Fi).")
                    } else if ud.nano == nil {
                        HStack { ProgressView(); Text("Đang nạp mô hình…").foregroundStyle(.secondary) }
                    }
                    Khung {
                        HStack {
                            Text("Kịch bản").font(.headline)
                            Spacer()
                            Button { nhap = true } label: { Label("Nhập tệp", systemImage: "doc.badge.plus") }
                                .buttonStyle(.bordered).controlSize(.small)
                            Menu {
                                Button("Dán từ bộ nhớ tạm") { if let s = UIPasteboard.general.string { ud.vanBan = s } }
                                Button("Văn bản mẫu") { ud.vanBan = UngDung.VAN_BAN_MAU }
                                Button("Xoá hết", role: .destructive) { ud.vanBan = "" }
                            } label: { Image(systemName: "ellipsis.circle").font(.title3) }
                        }
                        TextEditor(text: $ud.vanBan)
                            .focused($dangGo)
                            .font(.system(size: 16))
                            .frame(minHeight: 220, maxHeight: 380)
                            .padding(8)
                            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
                        Text(ud.thongKe).font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                        Text("Dòng bắt đầu bằng **##** là tiêu đề cảnh (không đọc, nghỉ dài). Chèn **[nghỉ 1.5]** để nghỉ 1,5 giây.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Khung {
                        Text("Giọng").font(.headline).frame(maxWidth: .infinity, alignment: .leading)
                        ChonGiong()
                        ThanhTruot(ten: "Tốc độ đọc", gt: $ud.cd.xuat.tocDo, min: 0.7, max: 1.5, buoc: 0.05, dinhDang: "%.2f×")
                        Button {
                            dangGo = false
                            ud.ngheThu()
                        } label: {
                            Label(ud.dangNghe ? "Đang tạo câu nghe thử…" : "Nghe thử câu đầu", systemImage: "speaker.wave.2")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .disabled(ud.nano == nil || ud.dangNghe)
                    }
                    KhungTao()
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationBarHidden(true)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Xong") { dangGo = false }
                }
            }
            .fileImporter(isPresented: $nhap, allowedContentTypes: TheThuyetMinh.kieuTep) { kq in
                if case .success(let u) = kq { ud.nhapTep(u) }
            }
        }
    }
}

struct DauTrang: View {
    var body: some View {
        HStack(spacing: 12) {
            Text("</>").font(.system(size: 18, weight: .heavy, design: .monospaced)).foregroundStyle(.white)
                .frame(width: 48, height: 48).background(LinearGradient(colors: [.xanh, .xanhDam], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 2) {
                Text("codeplus audio").font(.title2.bold())
                Text("Thuyết minh tiếng Việt · chạy ngay trên iPhone").font(.footnote).foregroundStyle(.secondary)
            }
            Spacer()
        }
    }
}

struct Khung<Noi: View>: View {
    @ViewBuilder var noi: Noi
    var body: some View {
        VStack(alignment: .leading, spacing: 10) { noi }
            .padding(14)
            .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 16))
    }
}

struct TheCanhBao: View {
    let chu: String
    var body: some View {
        Label { Text(.init(chu)) } icon: { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
            .font(.subheadline).padding(12).frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
    }
}

struct ChonGiong: View {
    @EnvironmentObject var ud: UngDung
    var body: some View {
        if ud.dsGiong.isEmpty {
            Text("Nạp mô hình để chọn giọng").foregroundStyle(.secondary)
        } else {
            Picker("Giọng đọc", selection: Binding(get: { ud.cd.giong }, set: { ud.chonGiong($0) })) {
                ForEach(ud.dsGiong, id: \.ten) { g in Text(g.nhan).tag(g.ten) }
            }
            .pickerStyle(.menu)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct KhungTao: View {
    @EnvironmentObject var ud: UngDung
    var body: some View {
        Khung {
            if ud.dangTao {
                Text("Đang tạo thuyết minh").font(.headline)
                ProgressView(value: ud.tienDo)
                Text(ud.moTaTienDo).font(.footnote).foregroundStyle(.secondary)
                Text("Để app mở trong lúc tạo (màn hình sẽ không tự tắt).").font(.caption).foregroundStyle(.secondary)
                Button(role: .destructive) { ud.dungTao() } label: { Label("Dừng", systemImage: "stop.fill").frame(maxWidth: .infinity) }
                    .buttonStyle(.bordered)
            } else {
                Button { ud.taoFile() } label: {
                    Label("Tạo file thuyết minh", systemImage: "play.fill").font(.headline).frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.borderedProminent)
                .disabled(ud.nano == nil || ud.vanBan.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                if !ud.moTaTienDo.isEmpty { Text(ud.moTaTienDo).font(.footnote).foregroundStyle(.secondary) }
                if let kq = ud.ketQua {
                    HStack {
                        Button { ud.phat(kq.tep) } label: { Label("Nghe", systemImage: "play.circle") }.buttonStyle(.bordered)
                        ShareLink(item: kq.tep) { Label("Chia sẻ / Lưu", systemImage: "square.and.arrow.up") }.buttonStyle(.bordered)
                        if let s = kq.srt { ShareLink(item: s) { Label("SRT", systemImage: "captions.bubble") }.buttonStyle(.bordered) }
                    }
                    Text("Tệp nằm trong app **Tệp** › **Trên iPhone** › **codeplus audio** › **Thuyet minh**.").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }
}

struct ThanhTruot: View {
    let ten: String
    @Binding var gt: Double
    let min: Double, max: Double, buoc: Double
    var dinhDang = "%.2f"
    var goiY: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(ten)
                Spacer()
                Text(String(format: dinhDang, gt)).monospacedDigit().foregroundStyle(Color.xanhDam)
            }.font(.subheadline)
            Slider(value: $gt, in: min...max, step: buoc)
            if let g = goiY { Text(g).font(.caption).foregroundStyle(.secondary) }
        }
    }
}

// MARK: - Giọng & âm thanh
struct TheCaiDat: View {
    @EnvironmentObject var ud: UngDung
    @State private var nhapGiong = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ChonGiong()
                    Button { nhapGiong = true } label: { Label("Thêm giọng từ tệp .bin", systemImage: "person.badge.plus") }
                    Button(role: .destructive) { ud.xoaGiongThem() } label: { Label("Xoá các giọng đã thêm", systemImage: "trash") }
                } header: { Text("Giọng đọc") } footer: {
                    Text("Tệp .bin tạo trên máy tính ở thẻ “📱 Giọng cho điện thoại” của codeplus audio (dùng chung với bản Android).")
                }
                Section("Nhịp đọc") {
                    ThanhTruot(ten: "Tốc độ", gt: $ud.cd.xuat.tocDo, min: 0.7, max: 1.5, buoc: 0.05, dinhDang: "%.2f×")
                    ThanhTruot(ten: "Nghỉ giữa câu", gt: $ud.cd.xuat.nghiCau, min: 0, max: 1.5, buoc: 0.05, dinhDang: "%.2f s")
                    ThanhTruot(ten: "Nghỉ khi xuống dòng", gt: $ud.cd.xuat.nghiDoan, min: 0, max: 3, buoc: 0.05, dinhDang: "%.2f s")
                    Toggle("Gộp câu ngắn đọc liền (tự nhiên hơn)", isOn: $ud.cd.xuat.gopCau)
                    ThanhTruot(ten: "Độ dài khúc đọc liền", gt: Binding(get: { Double(ud.cd.nano.khucToiDa) }, set: { ud.cd.nano.khucToiDa = Int($0) }),
                               min: 40, max: 240, buoc: 10, dinhDang: "%.0f kí tự")
                }
                Section {
                    ThanhTruot(ten: "Số bước khử nhiễu", gt: Binding(get: { Double(ud.cd.nano.buoc) }, set: { ud.cd.nano.buoc = Int($0) }),
                               min: 4, max: 32, buoc: 1, dinhDang: "%.0f", goiY: "Nhiều bước: mịn hơn, chậm hơn. Mặc định 16; 8 là bản nhanh.")
                    ThanhTruot(ten: "Bám văn bản / giọng (CFG)", gt: $ud.cd.nano.cfg, min: 0, max: 6, buoc: 0.1, dinhDang: "%.1f",
                               goiY: "Cao: rõ chữ, giống giọng mẫu hơn nhưng dễ gắt. Mặc định 3.")
                    ThanhTruot(ten: "Độ biến hoá (nhiệt độ)", gt: $ud.cd.nano.nhieu, min: 0.5, max: 1.3, buoc: 0.05, dinhDang: "%.2f")
                    ThanhTruot(ten: "Phân bổ bước (sway)", gt: $ud.cd.nano.sway, min: -1, max: 1, buoc: 0.1, dinhDang: "%.1f")
                    Stepper(value: $ud.cd.nano.hat, in: -1...999) {
                        Text("Hạt giống: " + (ud.cd.nano.hat < 0 ? "ngẫu nhiên" : "\(ud.cd.nano.hat)"))
                    }
                    Stepper(value: $ud.cd.nano.luong, in: 1...6) { Text("Luồng CPU: \(ud.cd.nano.luong) (áp dụng khi mở lại app)") }
                } header: { Text("Bộ đọc VieNeu Nano") }
                Section {
                    Toggle("Bật hậu kỳ", isOn: $ud.cd.xuat.hauKy.bat)
                    Toggle("Chuẩn hoá âm lượng", isOn: $ud.cd.xuat.hauKy.chuanHoa)
                    ThanhTruot(ten: "Mức chuẩn hoá", gt: $ud.cd.xuat.hauKy.mucChuan, min: -30, max: -12, buoc: 1, dinhDang: "%.0f dBFS")
                    ThanhTruot(ten: "Độ sáng giọng", gt: $ud.cd.xuat.hauKy.sang, min: -6, max: 6, buoc: 0.5, dinhDang: "%.1f dB")
                    ThanhTruot(ten: "Cắt tiếng ù dưới", gt: $ud.cd.xuat.hauKy.locTram, min: 0, max: 200, buoc: 10, dinhDang: "%.0f Hz")
                    ThanhTruot(ten: "Âm lượng thêm", gt: $ud.cd.xuat.hauKy.amLuong, min: -12, max: 12, buoc: 0.5, dinhDang: "%.1f dB")
                } header: { Text("Hậu kỳ") } footer: { Text("Đỉnh luôn giữ dưới −1,5 dBFS nên không bị méo.") }
                Section("Xuất file") {
                    Picker("Định dạng", selection: $ud.cd.xuat.dinhDang) {
                        Text("M4A (AAC, nhỏ gọn)").tag("m4a")
                        Text("WAV (không nén)").tag("wav")
                    }
                    Picker("Tần số mẫu", selection: $ud.cd.xuat.tanSoXuat) {
                        Text("24 kHz (gốc)").tag(24000)
                        Text("44,1 kHz").tag(44100)
                        Text("48 kHz (video)").tag(48000)
                    }
                    Toggle("Xuất kèm phụ đề .srt", isOn: $ud.cd.xuat.xuatSrt)
                    ThanhTruot(ten: "Khoảng lặng đầu file", gt: $ud.cd.xuat.nghiDau, min: 0, max: 3, buoc: 0.1, dinhDang: "%.1f s")
                    ThanhTruot(ten: "Khoảng lặng cuối file", gt: $ud.cd.xuat.nghiCuoi, min: 0, max: 5, buoc: 0.1, dinhDang: "%.1f s")
                }
                Section {
                    Button("Đặt lại tất cả về mặc định", role: .destructive) {
                        let g = ud.cd.giong
                        ud.cd = CaiDatApp()
                        ud.cd.giong = g
                    }
                }
            }
            .navigationTitle("Giọng & âm thanh")
            .fileImporter(isPresented: $nhapGiong, allowedContentTypes: [.data]) { kq in
                if case .success(let u) = kq { ud.nhapGiong(u) }
            }
        }
    }
}

// MARK: - Tệp đã tạo
struct TheTep: View {
    @EnvironmentObject var ud: UngDung
    var body: some View {
        NavigationStack {
            List {
                if ud.dsTep.isEmpty {
                    Text("Chưa có tệp nào. Tạo thuyết minh ở thẻ đầu tiên.").foregroundStyle(.secondary)
                }
                ForEach(ud.dsTep) { t in
                    HStack {
                        Image(systemName: t.url.pathExtension == "srt" ? "captions.bubble" : "waveform").foregroundStyle(Color.xanh)
                        VStack(alignment: .leading) {
                            Text(t.ten).font(.subheadline).lineLimit(1)
                            Text(t.ngay.formatted(date: .abbreviated, time: .shortened) + " · " + UngDung.mb(t.dungLuong))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if t.url.pathExtension != "srt" {
                            Button { ud.phat(t.url) } label: { Image(systemName: "play.circle.fill").font(.title2) }.buttonStyle(.plain)
                        }
                        ShareLink(item: t.url) { Image(systemName: "square.and.arrow.up") }.buttonStyle(.plain)
                    }
                    .swipeActions { Button("Xoá", role: .destructive) { ud.xoa(t) } }
                }
            }
            .navigationTitle("Đã tạo")
            .toolbar { Button { ud.dungPhat() } label: { Image(systemName: "stop.circle") } }
            .refreshable { ud.lamMoiDsTep() }
            .onAppear { ud.lamMoiDsTep() }
        }
    }
}

// MARK: - Mô hình
struct TheMoHinh: View {
    @EnvironmentObject var ud: UngDung
    @State private var hoiXoa = false
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Text("Trạng thái")
                        Spacer()
                        Text(ud.nano != nil ? "Sẵn sàng" : ud.dangNap ? "Đang nạp…" : ud.daTaiMoHinh ? "Đã tải" : "Chưa tải")
                            .foregroundStyle(ud.nano != nil ? Color.xanhDam : .secondary)
                    }
                    if ud.daTaiMoHinh { LabeledContent("Dung lượng", value: UngDung.mb(ud.dungLuongMoHinh)) }
                    if ud.nano != nil { LabeledContent("Số giọng", value: "\(ud.dsGiong.count)") }
                } header: { Text("VieNeu-TTS v3 Nano") } footer: {
                    Text("Mô hình chạy hoàn toàn trên iPhone, không cần mạng sau khi tải. Nguồn: huggingface.co/pnnbao-ump/VieNeu-TTS-v3-Nano.")
                }
                Section {
                    if ud.dangTai {
                        ProgressView(value: ud.tienDoTai)
                        Text(ud.moTaTai).font(.footnote).foregroundStyle(.secondary)
                        Button("Dừng tải", role: .destructive) { ud.dungTai() }
                    } else if !ud.daTaiMoHinh {
                        Button { ud.taiMoHinh() } label: { Label("Tải mô hình", systemImage: "arrow.down.circle.fill").font(.headline) }
                        if !ud.moTaTai.isEmpty { Text(ud.moTaTai).font(.footnote).foregroundStyle(.secondary) }
                        Text("Nên dùng Wi-Fi. Đứt mạng thì bấm Tải lại, app tải tiếp phần còn thiếu.").font(.caption).foregroundStyle(.secondary)
                    } else {
                        if ud.nano == nil && !ud.dangNap { Button("Nạp lại mô hình") { ud.napMoHinh() } }
                        Button("Xoá mô hình (giải phóng bộ nhớ)", role: .destructive) { hoiXoa = true }
                    }
                }
                Section("Giới thiệu") {
                    Text("codeplus audio · codeplus.vn\nTạo thuyết minh tiếng Việt cho video bài giảng, TikTok, Manim.")
                        .font(.footnote)
                }
            }
            .navigationTitle("Mô hình")
            .confirmationDialog("Xoá mô hình đã tải?", isPresented: $hoiXoa, titleVisibility: .visible) {
                Button("Xoá", role: .destructive) { ud.xoaMoHinh() }
            }
        }
    }
}
