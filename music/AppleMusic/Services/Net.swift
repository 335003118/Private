import Foundation

enum NetError: LocalizedError {
    case badURL
    case http(Int)
    case empty
    case decode

    var errorDescription: String? {
        switch self {
        case .badURL: return "链接格式不对"
        case .http(let code): return "服务器返回错误（\(code)）"
        case .empty: return "没有找到内容"
        case .decode: return "数据解析失败"
        }
    }
}

/// 简单的网络请求工具
enum Net {
    static let userAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 16_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/16.0 Mobile/15E148 Safari/604.1"

    static func encode(_ text: String) -> String {
        var cs = CharacterSet.urlQueryAllowed
        cs.remove(charactersIn: "&+=?%#")
        return text.addingPercentEncoding(withAllowedCharacters: cs) ?? text
    }

    static func data(from urlString: String, referer: String? = nil, timeout: TimeInterval = 15) async throws -> Data {
        guard let url = URL(string: urlString) else { throw NetError.badURL }
        var req = URLRequest(url: url)
        req.timeoutInterval = timeout
        req.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        if let referer {
            req.setValue(referer, forHTTPHeaderField: "Referer")
        }
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw NetError.http(http.statusCode)
        }
        return data
    }

    static func json(from urlString: String, referer: String? = nil, timeout: TimeInterval = 15) async throws -> Any {
        let data = try await data(from: urlString, referer: referer, timeout: timeout)
        guard let obj = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) else {
            throw NetError.decode
        }
        return obj
    }

    static func text(from urlString: String, referer: String? = nil, timeout: TimeInterval = 15) async throws -> String {
        let data = try await data(from: urlString, referer: referer, timeout: timeout)
        return String(data: data, encoding: .utf8) ?? ""
    }
}

/// 把 JSON 里的数字（Int / Double / NSNumber / String）都转成 Int
func intValue(_ any: Any?) -> Int {
    if let i = any as? Int { return i }
    if let d = any as? Double { return Int(d) }
    if let n = any as? NSNumber { return n.intValue }
    if let s = any as? String { return Int(s) ?? 0 }
    return 0
}

/// 把 JSON 里的数字转成 Double
func doubleValue(_ any: Any?) -> Double {
    if let d = any as? Double { return d }
    if let i = any as? Int { return Double(i) }
    if let n = any as? NSNumber { return n.doubleValue }
    if let s = any as? String { return Double(s) ?? 0 }
    return 0
}

/// http:// 链接统一升级成 https://（图片等静态资源用）
func httpsURLString(_ raw: String?) -> String? {
    guard let raw = raw, !raw.isEmpty else { return nil }
    if raw.hasPrefix("http://") {
        return "https://" + String(raw.dropFirst(7))
    }
    return raw
}
