//
//  SessionCoordinator.swift
//  fitness22 HomeTask
//
//  Created by Dominika Poleschuk on 06/02/2026.
//

import Foundation
import SwiftUI
import Combine

@MainActor
final class ViewModel: ObservableObject {
    // MARK: - Published State
    @Published var sessions: [Session] = []
    @Published var completed: Set<Int> = []
    @Published var selectedIndex: Int = 0
    @Published var scrollOffset: CGFloat = 0
    @Published var errorMessage: String?
    @Published var isInitialScrollDone: Bool = false
    
    // MARK: - Scroll Coordination
    private var scrollTrigger = PassthroughSubject<ScrollRequest, Never>()
    var scrollPublisher: AnyPublisher<ScrollRequest, Never> {
        scrollTrigger.eraseToAnyPublisher()
    }
    
    struct ScrollRequest {
        let targetIndex: Int
        let animated: Bool
        let isFromCarousel: Bool
    }
    
    private enum ChapterBackground {
        static func assetName(for cardIndex: Int) -> String {
            let clamped = max(0, min(cardIndex, 11))
            let chapter = (clamped / 4) + 1
            return "chapter\(chapter)_bg"
        }
    }
    
    // MARK: - Service
    private let service: SessionsService
    
    // MARK: - Computed Properties
    var currentSession: Session? {
        sessions.indices.contains(selectedIndex) ? sessions[selectedIndex] : nil
    }
    
    var headerChapterTitle: String {
        guard let currentSession else { return "" }
        return "CHAPTER \(currentSession.chapter)"
    }
    
    var headerPlanSubtitle: String {
        currentSession?.chapterName ?? ""
    }
    
    var backgroundAssetName: String {
        ChapterBackground.assetName(for: selectedIndex)
    }
    
    // MARK: - Init
    init(service: SessionsService = SessionsService()) {
        self.service = service
    }
    
    // MARK: - Actions
    func load() {
        service.updateSessions { [weak self] (result: Result<Void, SessionsError>) in
            guard let self else { return }
            
            switch result {
            case .success:
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.sessions = self.service.sessions
                    self.completed = self.service.completedSessionIndices
                    let initialIndex = self.service.initialSessionIndex()
                    self.selectedIndex = initialIndex
                    
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                        self.scrollTrigger.send(
                            ScrollRequest(
                                targetIndex: initialIndex,
                                animated: false,
                                isFromCarousel: true
                            )
                        )
                        
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                            self.isInitialScrollDone = true
                        }
                    }
                }
                
            case .failure(let error):
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.errorMessage = "\(error)"
                }
            }
        }
    }
    
    func selectSession(_ index: Int) {
        guard sessions.indices.contains(index) else { return }
        selectedIndex = index
        scrollTrigger.send(ScrollRequest(
            targetIndex: index,
            animated: true,
            isFromCarousel: true
        ))
    }
    
    func completeSession(_ index: Int) {
        guard sessions.indices.contains(index) else { return }
        
        selectedIndex = index
        
        service.markSessionCompleted(sessionIndex: index) { [weak self] (result: Result<Void, SessionsError>) in
            guard let self else { return }
            
            switch result {
            case .success:
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.completed = self.service.completedSessionIndices
                }
                
            case .failure(let error):
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.errorMessage = "\(error)"
                }
            }
        }
    }
}
