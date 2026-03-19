//
//  DIContainer.swift
//  NinjaNight
//
//  Created by NinjaNight on 2026/1/24.
//

import Foundation
import Swinject

// MARK: - DI Error

enum DIError: Error {
    case resolutionFailed(String)

    var localizedDescription: String {
        switch self {
        case .resolutionFailed(let details):
            return "Dependency injection resolution failed: \(details)"
        }
    }
}

// MARK: - DI Container

/// 全域依賴注入容器
/// 使用 Swinject 管理所有依賴的註冊和解析
final class DIContainer {
    
    // MARK: - Singleton
    
    static let shared = DIContainer()
    
    // MARK: - Properties
    
    let container: Container
    private let assembler: Assembler
    
    // MARK: - Initialization
    
    private init() {
        container = Container()
        
        // 組裝所有 Assembly
        assembler = Assembler([
            // Core Assemblies
            AppAssembly(),
            DomainAssembly(),
            ApplicationAssembly(),
            DataAssembly(),
            
            // Feature Assemblies
            AuthAssembly(),
            LobbyAssembly(),
            RoomAssembly(),
            GameAssembly()
        ], container: container)
    }
    
    // MARK: - Resolution

    /// 解析依賴
    func resolve<T>(_ type: T.Type) throws -> T {
        guard let resolved = container.resolve(type) else {
            Logger.critical("❌ Failed to resolve \(type) - check DI configuration")
            throw DIError.resolutionFailed("\(type)")
        }
        return resolved
    }

    /// 解析帶參數的依賴
    func resolve<T, Arg>(_ type: T.Type, argument: Arg) throws -> T {
        guard let resolved = container.resolve(type, argument: argument) else {
            Logger.critical("❌ Failed to resolve \(type) with argument \(argument) - check DI configuration")
            throw DIError.resolutionFailed("\(type) with argument \(argument)")
        }
        return resolved
    }

    /// 解析帶名稱和參數的依賴
    func resolve<T, Arg>(_ type: T.Type, name: String, argument: Arg) throws -> T {
        guard let resolved = container.resolve(type, name: name, argument: argument) else {
            Logger.critical("❌ Failed to resolve \(type) with name \(name) and argument \(argument) - check DI configuration")
            throw DIError.resolutionFailed("\(type) with name \(name) and argument \(argument)")
        }
        return resolved
    }

    /// 解析帶兩個參數的依賴
    func resolve<T, Arg1, Arg2>(_ type: T.Type, arguments arg1: Arg1, _ arg2: Arg2) throws -> T {
        guard let resolved = container.resolve(type, arguments: arg1, arg2) else {
            Logger.critical("❌ Failed to resolve \(type) with arguments - check DI configuration")
            throw DIError.resolutionFailed("\(type) with two arguments")
        }
        return resolved
    }
}

// MARK: - Property Wrapper for DI

/// 屬性包裝器，用於自動注入依賴
@propertyWrapper
struct Injected<T> {
    private let container: DIContainer

    var wrappedValue: T {
        // Property wrapper 必須返回值，若失敗則記錄並使用 fatalError
        // 這是設計階段的錯誤，應在開發時修復
        do {
            return try container.resolve(T.self)
        } catch {
            Logger.critical("❌ @Injected failed to resolve \(T.self): \(error)")
            fatalError("DI configuration error: \(error.localizedDescription)")
        }
    }

    init() {
        self.container = DIContainer.shared
    }
}
