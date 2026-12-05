//
//  ControlCrypto.swift
//  CheryClone
//
//  车控 PIN 加密。算法依据来自 cherycar 的导入符号：
//    SecKeyCreateWithData / SecKeyCreateEncryptedData
//    kSecAttrKeyTypeRSA / kSecAttrKeyClassPublic / kSecKeyAlgorithmRSAEncryptionPKCS1
//  以及报错文案「PIN 加密失败」「获取车控公钥失败：响应里没有公钥」。
//  即：服务端下发 RSA 公钥 → PKCS#1 v1.5 加密 PIN → Base64 上传。
//

import Foundation
import Security

enum ControlCrypto {

    /// 从服务端返回的字符串解析 RSA 公钥。
    /// 兼容 PEM（含 BEGIN/END 头）与裸 Base64（DER）两种形态。
    static func rsaPublicKey(from text: String) -> SecKey? {
        var body = text.trimmingCharacters(in: .whitespacesAndNewlines)

        // 去 PEM 头尾
        if body.contains("-----BEGIN") {
            body = body
                .components(separatedBy: .newlines)
                .filter { !$0.contains("-----") }
                .joined()
        }
        // 去掉可能的空白与换行
        body = body
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "\n", with: "")
            .replacingOccurrences(of: "\r", with: "")

        // 尝试 Base64
        if let data = Data(base64Encoded: body, options: .ignoreUnknownCharacters) {
            if let key = makeKey(from: data) { return key }
        }
        // 尝试 URL-safe Base64
        var safe = body
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        while safe.count % 4 != 0 { safe += "=" }
        if let data = Data(base64Encoded: safe), let key = makeKey(from: data) {
            return key
        }
        // 尝试十六进制
        if let data = hexData(body), let key = makeKey(from: data) {
            return key
        }
        return nil
    }

    private static func makeKey(from der: Data) -> SecKey? {
        // 裸 PKCS#1 RSAPublicKey 需要包一层 SubjectPublicKeyInfo（X.509）
        let attempts: [Data] = [der, wrapSPKI(der)].compactMap { $0 }

        for blob in attempts {
            let attrs: [String: Any] = [
                kSecAttrKeyType as String: kSecAttrKeyTypeRSA,
                kSecAttrKeyClass as String: kSecAttrKeyClassPublic,
                kSecAttrKeySizeInBits as String: blob.count * 8,
            ]
            if let key = SecKeyCreateWithData(blob as CFData, attrs as CFDictionary, nil) {
                return key
            }
        }
        return nil
    }

    /// 把 PKCS#1 裸密钥包成 SPKI：
    /// SEQUENCE { SEQUENCE { OID rsaEncryption, NULL }, BIT STRING { key } }
    private static func wrapSPKI(_ pkcs1: Data) -> Data? {
        // 仅处理长度 < 128 字节总长的情况（常见 2048/4096 位密钥会超过，走 DER 长度编码）
        func derLen(_ n: Int) -> [UInt8] {
            if n < 0x80 { return [UInt8(n)] }
            var bytes: [UInt8] = []
            var v = n
            while v > 0 { bytes.insert(UInt8(v & 0xFF), at: 0); v >>= 8 }
            return [0x80 | UInt8(bytes.count)] + bytes
        }

        let algId: [UInt8] = [
            0x30, 0x0D,                                     // SEQUENCE, 13 bytes
            0x06, 0x09, 0x2A, 0x86, 0x48, 0x86, 0xF7, 0x0D, 0x01, 0x01, 0x01,  // OID 1.2.840.113549.1.1.1
            0x05, 0x00,                                     // NULL
        ]
        let bitStringBody: [UInt8] = [0x00] + Array(pkcs1)   // 前置 0 表示无未用位
        let bitString: [UInt8] = [0x03] + derLen(bitStringBody.count) + bitStringBody
        let seqBody: [UInt8] = algId + bitString
        let seq: [UInt8] = [0x30] + derLen(seqBody.count) + seqBody
        return Data(seq)
    }

    /// PKCS#1 v1.5 加密 PIN，返回 Base64
    static func encryptPIN(_ pin: String, with key: SecKey) -> String? {
        guard let plain = pin.data(using: .utf8) else { return nil }
        var error: Unmanaged<CFError>?
        guard let cipher = SecKeyCreateEncryptedData(
            key,
            .rsaEncryptionPKCS1,
            plain as CFData,
            &error
        ) else {
            return nil
        }
        return (cipher as Data).base64EncodedString()
    }

    /// RSA 加密任意 UTF-8 载荷（签到等场景同样需要）
    static func encrypt(_ payload: String, with key: SecKey) -> String? {
        encryptPIN(payload, with: key)
    }

    private static func hexData(_ s: String) -> Data? {
        let clean = s.hasPrefix("0x") ? String(s.dropFirst(2)) : s
        guard clean.count % 2 == 0, clean.allSatisfy({ $0.isHexDigit }) else { return nil }
        var data = Data(capacity: clean.count / 2)
        var idx = clean.startIndex
        while idx < clean.endIndex {
            let next = clean.index(idx, offsetBy: 2)
            guard let b = UInt8(clean[idx..<next], radix: 16) else { return nil }
            data.append(b)
            idx = next
        }
        return data
    }
}
