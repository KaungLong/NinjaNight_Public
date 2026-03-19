//
//  CryptoUtils.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Foundation
import CryptoKit

// MARK: - CryptoUtils

/// 加密工具類
/// 提供 Sign in with Apple 所需的 Nonce 生成和雜湊功能
enum CryptoUtils {
    
    // MARK: - Nonce Generation
    
    /// 生成隨機 Nonce 字串
    /// - Parameter length: Nonce 長度（預設 32）
    /// - Returns: 隨機的十六進位字串
    static func randomNonceString(length: Int = 32) -> String {
        precondition(length > 0)
        var randomBytes = [UInt8](repeating: 0, count: length)
        let errorCode = SecRandomCopyBytes(kSecRandomDefault, randomBytes.count, &randomBytes)
        
        if errorCode != errSecSuccess {
            fatalError("Unable to generate nonce. SecRandomCopyBytes failed with OSStatus \(errorCode)")
        }
        
        let charset: [Character] = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
        let nonce = randomBytes.map { byte in
            charset[Int(byte) % charset.count]
        }
        
        return String(nonce)
    }
    
    // MARK: - SHA256
    
    /// 計算字串的 SHA256 雜湊值
    /// - Parameter input: 輸入字串
    /// - Returns: 十六進位格式的雜湊值
    static func sha256(_ input: String) -> String {
        let inputData = Data(input.utf8)
        let hashedData = SHA256.hash(data: inputData)
        let hashString = hashedData.compactMap {
            String(format: "%02x", $0)
        }.joined()
        
        return hashString
    }
}

// MARK: - Nonce Manager

/// Nonce 管理器
/// 用於在 Sign in with Apple 流程中暫存 raw nonce
final class NonceManager: @unchecked Sendable {
    
    // MARK: - Singleton
    
    static let shared = NonceManager()
    
    // MARK: - Properties
    
    private var currentNonce: String?
    private let lock = NSLock()
    
    // MARK: - Initialization
    
    private init() {}
    
    // MARK: - Public Methods
    
    /// 生成新的 Nonce 並儲存
    /// - Returns: Hashed nonce（用於傳給 Apple）
    func generateNonce() -> String {
        lock.lock()
        defer { lock.unlock() }
        
        let nonce = CryptoUtils.randomNonceString()
        currentNonce = nonce
        
        Logger.auth("Generated new nonce for Apple Sign In")
        return CryptoUtils.sha256(nonce)
    }
    
    /// 取得當前的 raw nonce
    /// - Returns: Raw nonce 字串
    func getCurrentNonce() -> String? {
        lock.lock()
        defer { lock.unlock() }
        return currentNonce
    }
    
    /// 清除當前的 nonce
    func clearNonce() {
        lock.lock()
        defer { lock.unlock() }
        currentNonce = nil
    }
}
