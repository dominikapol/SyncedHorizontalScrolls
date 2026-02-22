//
//  SessionDifficulty.swift
//  fitness22 HomeTask
//
//  Created by Dominika Poleschuk on 02/02/2026.
//

import Foundation

public enum SessionDifficulty: String, Codable, Hashable {
    case easy = "Easy"
    case medium = "Medium"
    case hard = "Hard"
}

public extension SessionDifficulty {
    var intensityImageName: String {
        switch self {
        case .easy: return "intensity_1_dark"
        case .medium: return "intensity_2_dark"
        case .hard: return "intensity_3_dark"
        }
    }
}
