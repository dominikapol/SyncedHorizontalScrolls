//
//  SessionsPayload.swift
//  fitness22 HomeTask
//
//  Created by Dominika Poleschuk on 02/02/2026.
//

import Foundation

public struct SessionsPayload: Decodable {
    public let array: [Session]
}
