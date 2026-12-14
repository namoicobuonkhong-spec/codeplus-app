// Tải 6 tệp mô hình VieNeu Nano từ HuggingFace (một lần), tải tiếp được nếu đứt mạng.
import CodeplusCore
import Foundation

final class TaiVe: NSObject, URLSessionDataDelegate {
    private var session: URLSession!
    private var fh: FileHandle?
    private var daCo: Int64 = 0
    private var tong: Int64 = -1
    private var tienDo: ((Int64, Int64) -> Void)?
    private var xong: CheckedContinuation<Void, Error>?
    private var loi: Error?

    override init() {
        super.init()
        let c = URLSessionConfiguration.default
        c.timeoutIntervalForRequest = 60
        c.waitsForConnectivity = true
        session = URLSession(configuration: c, delegate: self, delegateQueue: nil)
    }

    /// Tải toàn bộ mô hình vào thuMuc. baoCao(tên tệp, thứ tự, số tệp, đã tải, tổng).
    func taiMoHinh(vao thuMuc: URL, baoCao: @escaping (String, Int, Int, Int64, Int64) -> Void) async throws {
        try FileManager.default.createDirectory(at: thuMuc, withIntermediateDirectories: true)
        let ds = VieNeuNano.TEP
        for (i, t) in ds.enumerated() {
            let dich = thuMuc.appendingPathComponent(t)
            if FileManager.default.fileExists(atPath: dich.path) { continue }
            let tam = thuMuc.appendingPathComponent(t + ".part")
            var lanThu = 0
            while true {
                do {
                    try await taiMot(URL(string: VieNeuNano.KHO + t + "?download=true")!, tam) { a, b in
                        baoCao(t, i, ds.count, a, b)
                    }
                    break
                } catch {
                    lanThu += 1
                    if lanThu >= 4 || error is CancellationError { throw error }
                    try await Task.sleep(nanoseconds: 2_000_000_000)
                }
            }
            try? FileManager.default.removeItem(at: dich)
            try FileManager.default.moveItem(at: tam, to: dich)
        }
    }

    private func taiMot(_ url: URL, _ tam: URL, _ td: @escaping (Int64, Int64) -> Void) async throws {
        if !FileManager.default.fileExists(atPath: tam.path) {
            FileManager.default.createFile(atPath: tam.path, contents: nil)
        }
        let co = (try? FileManager.default.attributesOfItem(atPath: tam.path)[.size] as? Int64) ?? 0
        var rq = URLRequest(url: url)
        rq.setValue("codeplus-audio-ios/1.0", forHTTPHeaderField: "User-Agent")
        if co > 0 { rq.setValue("bytes=\(co)-", forHTTPHeaderField: "Range") }
        daCo = co
        tong = -1
        loi = nil
        tienDo = td
        let h = try FileHandle(forWritingTo: tam)
        try h.seekToEnd()
        fh = h
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (c: CheckedContinuation<Void, Error>) in
                xong = c
                session.dataTask(with: rq).resume()
            }
        } onCancel: {
            session.getAllTasks { $0.forEach { $0.cancel() } }
        }
    }

    func urlSession(_ s: URLSession, dataTask: URLSessionDataTask, didReceive r: URLResponse,
                    completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        guard let h = r as? HTTPURLResponse else { completionHandler(.cancel); return }
        if h.statusCode == 416 {               // đã đủ
            tong = daCo
            completionHandler(.cancel)
            return
        }
        if h.statusCode == 200 && daCo > 0 {   // máy chủ không hỗ trợ tải tiếp: ghi lại từ đầu
            try? fh?.truncate(atOffset: 0)
            daCo = 0
        }
        guard h.statusCode == 200 || h.statusCode == 206 else {
            loi = LoiTep.hong("Máy chủ trả mã \(h.statusCode)")
            completionHandler(.cancel)
            return
        }
        tong = r.expectedContentLength >= 0 ? r.expectedContentLength + daCo : -1
        completionHandler(.allow)
    }

    func urlSession(_ s: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        fh?.write(data)
        daCo += Int64(data.count)
        tienDo?(daCo, tong)
    }

    func urlSession(_ s: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        try? fh?.close()
        fh = nil
        let c = xong
        xong = nil
        if let l = loi {
            c?.resume(throwing: l)
        } else if let e = error as NSError?, !(e.code == NSURLErrorCancelled && tong == daCo) {
            c?.resume(throwing: e.code == NSURLErrorCancelled ? CancellationError() : e)
        } else if tong > 0 && daCo < tong {
            c?.resume(throwing: LoiTep.hong("Mất kết nối giữa chừng"))
        } else {
            c?.resume()
        }
    }
}
