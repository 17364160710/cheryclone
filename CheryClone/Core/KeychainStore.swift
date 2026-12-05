//
//  KeychainStore.swift
//  CheryClone
//
//  凭证与车控 PIN 的存储。
//  对齐 cherycar 的实现语义：
//    「登录会话保存在系统钥匙串中；退出登录即清除」
//    「PIN 只在本机内存中使用，验证后约 10 分钟内免重复输入，永不写入存储」
//    「预填车控密码」设置为可选，开启后才落钥匙串
//

import Foundation
import Security

enum KeychainStore {

    private static let service = "com.cheryclone.session"
    private static let pinService = "com.cheryclone.pin"
    private static let pinAccount = "controlPin"

    // MARK: - 泛型读写

    @discardableResult
    static func set(_ data: Data, service: String, account: String) -> Bool {
        delete(service: service, account: account)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
            kSecValueData as String: data,
        ]
        return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
    }

    static func get(service: String, account: String) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var out: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &out) == errSecSuccess else { return nil }
        return out as? Data
    }

    @discardableResult
    static func delete(service: String, account: String) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        let status = SecItemDelete(query as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }

    // MARK: - 会话

    static func saveCredentials(_ c: LoginCredentials) {
        guard let data = try? JSONEncoder().encode(c) else { return }
        set(data, service: service, account: "credentials")
    }

    static func loadCredentials() -> LoginCredentials? {
        guard let data = get(service: service, account: "credentials") else { return nil }
        return try? JSONDecoder().decode(LoginCredentials.self, from: data)
    }

    static func clearCredentials() {
        delete(service: service, account: "credentials")
    }

    // MARK: - 预存车控 PIN

    static func savePIN(_ pin: String) {
        guard let data = pin.data(using: .utf8) else { return }
        set(data, service: pinService, account: pinAccount)
    }

    static func loadPIN() -> String? {
        guard let data = get(service: pinService, account: pinAccount) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func clearPIN() {
        delete(service: pinService, account: pinAccount)
    }

    /// 上次登录通过的手机号（对应 cherycar 的 auth.lastPassPhone）
    static var lastPassPhone: String? {
        get { UserDefaults.standard.string(forKey: "auth.lastPassPhone") }
        set {
            if let v = newValue { UserDefaults.standard.set(v, forKey: "auth.lastPassPhone") }
            else { UserDefaults.standard.removeObject(forKey: "auth.lastPassPhone") }
        }
    }
}
