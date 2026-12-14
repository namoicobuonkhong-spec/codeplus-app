// Lớp bọc tối giản quanh C API của ONNX Runtime (dùng chung cho iOS và macOS).
import COrt
import Foundation

enum Ort {
    static let api: OrtApi = {
        guard let base = OrtGetApiBase(), let p = base.pointee.GetApi(UInt32(ORT_API_VERSION)) else {
            fatalError("Không lấy được ONNX Runtime API")
        }
        return p.pointee
    }()

    static func ck(_ s: OpaquePointer?) throws {
        guard let s = s else { return }
        let msg = api.GetErrorMessage(s).map { String(cString: $0) } ?? "lỗi"
        api.ReleaseStatus(s)
        throw LoiTep.hong("ONNX Runtime: " + msg)
    }

    static let boNho: OpaquePointer = {
        var m: OpaquePointer?
        _ = api.CreateCpuMemoryInfo(OrtArenaAllocator, OrtMemTypeDefault, &m)
        return m!
    }()

    static let capPhat: UnsafeMutablePointer<OrtAllocator> = {
        var a: UnsafeMutablePointer<OrtAllocator>?
        _ = api.GetAllocatorWithDefaultOptions(&a)
        return a!
    }()
}

final class MoiTruongOrt {
    let env: OpaquePointer
    init() throws {
        var e: OpaquePointer?
        try Ort.ck(Ort.api.CreateEnv(ORT_LOGGING_LEVEL_WARNING, "codeplus", &e))
        env = e!
    }
    deinit { Ort.api.ReleaseEnv(env) }
}

/// Một tensor ONNX giữ luôn vùng nhớ dữ liệu của nó.
final class GiaTriOrt {
    let v: OpaquePointer
    private let du: UnsafeMutableRawPointer?
    private let soHuu: Bool

    init(nhan v: OpaquePointer) {
        self.v = v
        du = nil
        soHuu = true
    }

    init<T>(_ mang: [T], _ shape: [Int], _ kieu: ONNXTensorElementDataType) throws {
        let n = max(1, mang.count * MemoryLayout<T>.stride)
        let p = UnsafeMutableRawPointer.allocate(byteCount: n, alignment: 16)
        mang.withUnsafeBytes { src in if src.count > 0 { p.copyMemory(from: src.baseAddress!, byteCount: src.count) } }
        du = p
        soHuu = true
        var hinh = shape.map { Int64($0) }
        var out: OpaquePointer?
        let st = hinh.withUnsafeMutableBufferPointer { h in
            Ort.api.CreateTensorWithDataAsOrtValue(Ort.boNho, p, mang.count * MemoryLayout<T>.stride, h.baseAddress, h.count, kieu, &out)
        }
        try Ort.ck(st)
        v = out!
    }

    deinit {
        if soHuu { Ort.api.ReleaseValue(v) }
        du?.deallocate()
    }

    static func float(_ x: [Float], _ shape: [Int]) throws -> GiaTriOrt {
        try GiaTriOrt(x, shape, ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT)
    }

    static func long(_ x: [Int64], _ shape: [Int]) throws -> GiaTriOrt {
        try GiaTriOrt(x, shape, ONNX_TENSOR_ELEMENT_DATA_TYPE_INT64)
    }

    static func bool(_ x: [Bool]) throws -> GiaTriOrt {
        try GiaTriOrt(x.map { UInt8($0 ? 1 : 0) }, [1, x.count], ONNX_TENSOR_ELEMENT_DATA_TYPE_BOOL)
    }

    func hinh() throws -> [Int] {
        var info: OpaquePointer?
        try Ort.ck(Ort.api.GetTensorTypeAndShape(v, &info))
        defer { Ort.api.ReleaseTensorTypeAndShapeInfo(info) }
        var n = 0
        try Ort.ck(Ort.api.GetDimensionsCount(info, &n))
        var d = [Int64](repeating: 0, count: n)
        try Ort.ck(Ort.api.GetDimensions(info, &d, n))
        return d.map { Int($0) }
    }

    func mangFloat() throws -> [Float] {
        let n = try hinh().reduce(1, *)
        var p: UnsafeMutableRawPointer?
        try Ort.ck(Ort.api.GetTensorMutableData(v, &p))
        guard let q = p, n > 0 else { return [] }
        return Array(UnsafeBufferPointer(start: q.assumingMemoryBound(to: Float.self), count: n))
    }
}

final class PhienOrt {
    let s: OpaquePointer
    let tenRa: [String]

    init(_ mt: MoiTruongOrt, _ duongDan: String, luong: Int) throws {
        var so: OpaquePointer?
        try Ort.ck(Ort.api.CreateSessionOptions(&so))
        defer { Ort.api.ReleaseSessionOptions(so) }
        try Ort.ck(Ort.api.SetIntraOpNumThreads(so, Int32(luong)))
        try Ort.ck(Ort.api.SetInterOpNumThreads(so, 1))
        try Ort.ck(Ort.api.SetSessionGraphOptimizationLevel(so, ORT_ENABLE_ALL))
        _ = Ort.api.AddSessionConfigEntry(so, "session.intra_op.allow_spinning", "0")
        var ss: OpaquePointer?
        try Ort.ck(Ort.api.CreateSession(mt.env, duongDan, so, &ss))
        s = ss!
        var n = 0
        try Ort.ck(Ort.api.SessionGetOutputCount(s, &n))
        var ds: [String] = []
        for i in 0..<n {
            var c: UnsafeMutablePointer<CChar>?
            try Ort.ck(Ort.api.SessionGetOutputName(s, i, Ort.capPhat, &c))
            ds.append(String(cString: c!))
            _ = Ort.api.AllocatorFree(Ort.capPhat, c)
        }
        tenRa = ds
    }

    deinit { Ort.api.ReleaseSession(s) }

    /// Chạy và trả về đầu ra thứ nhất.
    func chay(_ vao: [String: GiaTriOrt]) throws -> GiaTriOrt {
        let ten = Array(vao.keys)
        let cTen = ten.map { strdup($0) }
        let cRa = [strdup(tenRa[0])]
        defer { cTen.forEach { free($0) }; cRa.forEach { free($0) } }
        let gt: [OpaquePointer?] = ten.map { vao[$0]!.v }
        var out: [OpaquePointer?] = [nil]
        let tenC: [UnsafePointer<CChar>?] = cTen.map { UnsafePointer($0) }
        let raC: [UnsafePointer<CChar>?] = cRa.map { UnsafePointer($0) }
        let st = Ort.api.Run(s, nil, tenC, gt, gt.count, raC, 1, &out)
        try Ort.ck(st)
        withExtendedLifetime(vao) {}
        return GiaTriOrt(nhan: out[0]!)
    }
}
