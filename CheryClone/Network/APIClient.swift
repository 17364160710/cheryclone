//
//  APIClient.swift
//  CheryClone
//
//  URLSession 封装。承担：UA 注入、Bearer 注入、统一错误映射、
//  401 归一到 EndpointError.unauthorized（与实测的 Spring Gateway 行为一致）。
//

import Foundation

final class APIClient {

    static let shared = APIClient()

    private let session: URLSession
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder

    /// 当前凭证，由 AppStore 写入
    var credentials: LoginCredentials = LoginCredentials()
    /// 运行时配置
    var config: AppConfig = AppConfig()

    private init() {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 20
        cfg.timeoutIntervalForResource = 60
        cfg.waitsForConnectivity = false
        cfg.httpAdditionalHeaders = ["Accept-Language": "zh-CN,zh;q=0.9"]
        session = URLSession(configuration: cfg)

        decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .useDefaultKeys
        encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .useDefaultKeys
    }

    // MARK: - 请求

    struct Request {
        var method: String = "GET"
        var host: String
        var path: String
        var query: [String: String] = [:]
        var body: AnyEncodable?
        var headers: [String: String] = [:]
        var requiresAuth: Bool = true
        var timeout: TimeInterval?

        init(_ method: String, host: String, path: String) {
            self.method = method
            self.host = host
            self.path = path
        }

        /// 便利：直接传 [String: String]
        mutating func setBody(_ dict: [String: String]) {
            body = AnyEncodable(dict)
        }
    }

    /// 发送并解码
    func send<T: Decodable>(_ req: Request, as type: T.Type) async throws -> T {
        let data = try await sendRaw(req)
        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            // 先尝试业务错误结构
            if let biz = try? decoder.decode(BusinessErrorBody.self, from: data),
               biz.isFailure {
                throw APIError.business(code: biz.code ?? "", message: biz.message ?? biz.msg ?? "")
            }
            throw APIError.decoding(String(describing: error))
        }
    }

    /// 发送并返回原始字节
    @discardableResult
    func sendRaw(_ req: Request) async throws -> Data {
        guard let url = buildURL(req) else {
            throw APIError.network("请求构造失败")
        }

        var urlReq = URLRequest(url: url)
        urlReq.httpMethod = req.method
        urlReq.timeoutInterval = req.timeout ?? 20

        // 必备头
        urlReq.setValue(config.userAgent, forHTTPHeaderField: "User-Agent")
        urlReq.setValue("application/json, text/plain, */*", forHTTPHeaderField: "Accept")
        if let body = req.body {
            urlReq.setValue("application/json; charset=UTF-8", forHTTPHeaderField: "Content-Type")
            urlReq.httpBody = try encoder.encode(body)
        }

        // 鉴权
        if req.requiresAuth {
            if credentials.hasControlToken && req.host == Hosts.cloudrive {
                // 车控网关用短时 JWT
                urlReq.setValue("Bearer \(credentials.jtwToken)", forHTTPHeaderField: "Authorization")
            } else if !credentials.accessToken.isEmpty {
                urlReq.setValue("Bearer \(credentials.accessToken)", forHTTPHeaderField: "Authorization")
            } else {
                throw EndpointError.unauthorized
            }
        }

        // 业务头：TSP 身份
        if !credentials.sdkToken.isEmpty {
            urlReq.setValue(credentials.sdkToken, forHTTPHeaderField: "sdkToken")
        }
        if !credentials.asdId.isEmpty {
            urlReq.setValue(credentials.asdId, forHTTPHeaderField: "asdId")
        }
        if !credentials.dtspId.isEmpty {
            urlReq.setValue(credentials.dtspId, forHTTPHeaderField: "dtspId")
        }
        if !credentials.vin.isEmpty {
            urlReq.setValue(credentials.vin, forHTTPHeaderField: "vin")
        }
        for (k, v) in req.headers {
            urlReq.setValue(v, forHTTPHeaderField: k)
        }

        do {
            let (data, resp) = try await session.data(for: urlReq)
            guard let http = resp as? HTTPURLResponse else {
                throw APIError.network("响应类型异常")
            }
            switch http.statusCode {
            case 200...299:
                return data
            case 401:
                throw EndpointError.unauthorized
            case 403:
                // 车友版实测会被服务端拒绝并要求授权
                throw APIError.business(code: "403", message: "该手机号未获得授权，请联系管理员")
            default:
                let snippet = String(data: data.prefix(200), encoding: .utf8)
                throw APIError.http(http.statusCode, snippet)
            }
        } catch let e as APIError {
            throw e
        } catch let e as EndpointError {
            throw e
        } catch {
            throw APIError.network((error as NSError).localizedDescription)
        }
    }

    // MARK: - URL 构造

    private func buildURL(_ req: Request) -> URL? {
        guard !req.path.isEmpty else { return nil }
        guard var comps = URLComponents(string: req.host + req.path) else { return nil }
        if !req.query.isEmpty {
            comps.queryItems = req.query.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        return comps.url
    }

    // MARK: - 辅助

    /// 任意 Encodable 擦除
    struct AnyEncodable: Encodable {
        private let encodeImpl: (Encoder) throws -> Void

        init<E: Encodable>(_ wrapped: E) {
            encodeImpl = { try wrapped.encode(to: $0) }
        }

        func encode(to encoder: Encoder) throws { try encodeImpl(encoder) }
    }

    /// 兼容多种业务包装：{code,message} / {resultCode,message} / {success,msg}
    struct BusinessErrorBody: Decodable {
        var code: String?
        var resultCode: String?
        var message: String?
        var msg: String?
        var success: Bool?

        enum CodingKeys: String, CodingKey {
            case code, resultCode, message, msg, success
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            // 类型可能是 String 也可能是 Int
            code = BusinessErrorBody.flexString(c, .code)
            resultCode = BusinessErrorBody.flexString(c, .resultCode)
            message = try? c.decodeIfPresent(String.self, forKey: .message)
            msg = try? c.decodeIfPresent(String.self, forKey: .msg)
            success = try? c.decodeIfPresent(Bool.self, forKey: .success)
        }

        static func flexString(_ c: KeyedDecodingContainer<CodingKeys>, _ key: CodingKeys) -> String? {
            if let s = try? c.decodeIfPresent(String.self, forKey: key) { return s }
            if let i = try? c.decodeIfPresent(Int.self, forKey: key) { return String(i) }
            return nil
        }

        var isFailure: Bool {
            if success == false { return true }
            let c = code ?? resultCode
            guard let c = c, c != "0", c != "200", c.uppercased() != "SUCCESS" else { return false }
            return true
        }
    }
}

// MARK: - JWT

extension APIClient {
    /// 解析 JWT 的 exp，用于 jtwUntil 推算
    static func jwtExpiry(_ token: String) -> Date? {
        let parts = token.split(separator: ".")
        guard parts.count >= 2 else { return nil }
        var b64 = String(parts[1])
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        while b64.count % 4 != 0 { b64 += "=" }
        guard let data = Data(base64Encoded: b64),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let exp = obj["exp"] as? TimeInterval else { return nil }
        return Date(timeIntervalSince1970: exp)
    }
}
