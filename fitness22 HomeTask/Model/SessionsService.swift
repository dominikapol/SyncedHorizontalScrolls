//
//  SessionsService.swift
//  fitness22 HomeTask
//
//  Created by Dominika Poleschuk on 02/02/2026.
//

import Foundation

public final class SessionsService {
    
    public typealias Completion<T> = (Result<T, SessionsError>) -> Void
    
    private let defaults: UserDefaults
    private enum DefaultsKey {
        static let completed = "completed_sessions"
    }
    
    private let workQueue: DispatchQueue
    private let callbackQueue: DispatchQueue
    
    private var sessionsStorage: [Session] = []
    
    // MARK: - Init
    public init(
        defaults: UserDefaults = .standard,
        workQueue: DispatchQueue = DispatchQueue(label: "fitness22.fitness.sessions.service.serial"),
        callbackQueue: DispatchQueue = .main
    ) {
        self.defaults = defaults
        self.workQueue = workQueue
        self.callbackQueue = callbackQueue
    }
    
    public var sessions: [Session] {
        workQueue.sync { sessionsStorage }
    }
    
    public var completedSessionIndices: Set<Int> {
        workQueue.sync { readCompletedIndices() }
    }
    
    // MARK: - Load sessions.json
    
    public func updateSessions(completion: @escaping Completion<Void>) {
        workQueue.async { [weak self] in
            guard let self else { return }
            do {
                let url = Bundle.main.url(forResource: "sessions", withExtension: "json")
                guard let url else {
                    throw NSError(domain: "SessionsService", code: 1, userInfo: [
                        NSLocalizedDescriptionKey: "sessions.json not found in bundle"
                    ])
                }
                
                let data = try Data(contentsOf: url)
                let payload = try JSONDecoder().decode(SessionsPayload.self, from: data)
                self.sessionsStorage = payload.array
                
                self.callbackQueue.async { completion(.success(())) }
            } catch {
                self.callbackQueue.async { completion(.failure(.cantUpdateSessions(reason: error)))
                }
            }
        }
    }
    
    // MARK: - Mutations
    public func markSessionCompleted(sessionIndex: Int, completion: @escaping Completion<Void>) {
        workQueue.async { [weak self] in
            guard let self else { return }
            
            var completed = self.readCompletedIndices()
            completed.insert(sessionIndex)
            
            self.writeCompletedIndices(completed)
            
            self.callbackQueue.async { completion(.success(())) }
        }
    }
    
    // MARK: - Private storage helpers
    private func readCompletedIndices() -> Set<Int> {
        if let data = defaults.data(forKey: DefaultsKey.completed),
           let decoded = try? JSONDecoder().decode(Set<Int>.self, from: data)
        {
        return decoded
        }
        return []
    }
    
    private func writeCompletedIndices(_ value: Set<Int>) {
        if let data = try? JSONEncoder().encode(value) {
            defaults.set(data, forKey: DefaultsKey.completed)
        } else {
            assertionFailure("Failed to encode completed indices")
        }
    }
    
    public func initialSessionIndex() -> Int {
        workQueue.sync {
            let total = sessionsStorage.count
            guard total > 0 else { return 0 }
            
            let completed = readCompletedIndices()
            guard let lastCompleted = completed.max() else { return 0 }
            
            return nextSessionIndex(after: lastCompleted)
        }
    }
    
    public func nextSessionIndex(after currentIndex: Int) -> Int {
        let total = sessionsStorage.count
        guard total > 0 else { return 0 }
        
        let completed = readCompletedIndices()
        
        if total > 1 {
            let start = min(max(currentIndex + 1, 0), total)
            if start < total {
                for i in start..<total where !completed.contains(i) { return i }
            }
            let end = min(max(currentIndex, 0), total - 1)
            for i in 0...end where !completed.contains(i) { return i }
        }
        
        return total - 1
    }
}
