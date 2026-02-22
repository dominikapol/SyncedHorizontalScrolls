//
//  Session.swift
//  fitness22 HomeTask
//
//  Created by Dominika Poleschuk on 02/02/2026.
//

import Foundation

public struct Session: Codable, Equatable {
    public let chapter: Int
    public let chapterName: String
    public let length: Int
    public let difficulty: SessionDifficulty
    public let quote: String
    public let quoteAuthor: String
}

// Extension for safe array access
extension Array {
    subscript(safe index: Index) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

public enum SessionsError: Error {
    case cantUpdateSessions(reason: Error)
}
