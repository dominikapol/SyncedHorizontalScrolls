//
//  SessionCard.swift
//  fitness22 HomeTask
//
//  Created by Dominika Poleschuk on 02/02/2026.
//

import Foundation
import SwiftUI

struct SessionCard: View {
    let sessionNumber: Int
    let difficultyImageName: String
    let durationText: String
    let difficultyText: String
    let quote: String
    let author: String
    let onDidIt: () -> Void
    
    @State private var showAlert = false

    var body: some View {
        VStack(spacing: 14) {
            sessionDetailsView
            quoteView
            startButton
        }
        .background(
            RoundedRectangle(cornerRadius: 16)
                .foregroundStyle(.white.opacity(0.9))
        )
        .frame(maxWidth: 370, maxHeight: 320)
    }
    
    private var sessionDetailsView: some View {
        ZStack {
            HStack {
                Spacer()
                Image(systemName: "crown")
                    .foregroundColor(Color.gray.opacity(0.75))
                    .padding(.top, -8)
                    .padding(.horizontal, 24)
            }
            VStack(spacing: 8) {
                Text("Session \(sessionNumber)")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.black.opacity(0.75))
                    .padding(.top, 24)
                
                Rectangle()
                    .fill(Color.gray.opacity(0.3))
                    .frame(maxWidth: .infinity, maxHeight: 1)
                    .padding(.horizontal, 24)
                
                HStack(spacing: 8) {
                    Label(durationText, image: "session_duration")
                    Spacer()
                        .frame(width: 12)
                    Label(difficultyText, image: "\(difficultyImageName)")
                }
                .font(.system(size: 16, weight: .light))
                .foregroundStyle(.black)
            }
        }
    }
    
    private var quoteView: some View {
        VStack(spacing: 8) {
            Text("“\(quote)”")
                .font(.system(size: 16, weight: .light))
                .multilineTextAlignment(.center)
                .foregroundStyle(.black)
                .lineLimit(3)
                .padding(.horizontal, 16)

            Text(author)
                .font(.system(size: 10, weight: .light))
                .foregroundStyle(.black)
        }
        .padding(.top, 8)
    }
    
    private var startButton: some View {
        Button {
            showAlert = true
            onDidIt()
        } label: {
            Text("Did it")
                .font(.system(size: 20, weight: .light))
                .foregroundStyle(.black)
                .padding(.vertical, 16)
                .background(
                    RoundedRectangle(cornerRadius: 32)
                        .fill(Color(red: 0.50, green: 0.90, blue: 0.86))
                        .frame(width: 160, height: 48)
                )
        }
        .alert(isPresented: $showAlert) {
            Alert(
                title: Text(
                    "“Why don’t programmers like nature?”"
                ),
                message:
                    Text(
                        "“Too many bugs.”"
                    ),
                primaryButton: .default(Text("Meh..")),
                secondaryButton: .cancel(Text("LOL"))
            )
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
        .padding(.bottom, 16)
    }
}
