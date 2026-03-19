//
//  RealtimeDatabaseAccessor.swift
//  NinjaNight
//

import Foundation
@preconcurrency import FirebaseDatabase

enum RealtimeDatabaseAccessor {
    nonisolated static func reference(at path: String) -> DatabaseReference {
        Database.database(url: Constants.Firebase.realtimeDatabaseURL).reference(withPath: path)
    }

    nonisolated static func snapshot(at path: String) async throws -> DataSnapshot {
        try await reference(at: path).getData()
    }
}
