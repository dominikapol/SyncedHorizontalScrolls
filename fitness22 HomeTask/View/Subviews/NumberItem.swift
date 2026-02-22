//
//  NumberItem.swift
//  fitness22 HomeTask
//
//  Created by Dominika Poleschuk on 02/02/2026.
//

import Foundation
import SwiftUI

struct NumberItem: View {
    let number: Int
    let isSelected: Bool
    let isCompleted: Bool
    
    var body: some View {
        ZStack {
            HStack(spacing: 6) {
                if isCompleted {
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white.opacity(0.9))
                } else {
                    Text("\(number)")
                        .font(.system(size: 18, weight: isSelected ? .bold : .light))
                        .foregroundStyle(.white.opacity(0.9))
                }
            }
        }
        .frame(height: 44)
    }
}
