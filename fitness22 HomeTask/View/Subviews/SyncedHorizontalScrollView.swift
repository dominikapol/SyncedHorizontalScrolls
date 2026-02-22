//
//  SessionCard.swift
//  fitness22 HomeTask
//
//  Created by Dominika Poleschuk on 02/02/2026.
//

import Foundation
import SwiftUI
import UIKit
import Combine

@MainActor
final class SyncedScrollState: ObservableObject {
    @Published var offsetPercent: CGFloat = 0
    @Published var carouselPage: CGFloat = 0
    
    var currentlyScrollingScrollViewID: UUID?
}

// MARK: - Synced UIScrollView wrapper

struct SyncedHorizontalScrollView<Content: View>: UIViewRepresentable {
    
    struct Config {
        var step: CGFloat
        var itemCount: Int
        var decelerationRate: UIScrollView.DecelerationRate = .fast
        var contentInsetAdjustmentNever: Bool = true
        var publishesPageFloat: Bool = false
        var scrollOffsetUpdate: ((CGFloat) -> Void)? = nil
        var onIndexChanged: ((Int) -> Void)? = nil
    }
    
    @ObservedObject var state: SyncedScrollState
    let id: UUID
    let config: Config
    let content: Content
    let scrollRequestPublisher: AnyPublisher<ViewModel.ScrollRequest, Never>?
    
    init(
        id: UUID,
        state: SyncedScrollState,
        config: Config,
        scrollRequestPublisher: AnyPublisher<ViewModel.ScrollRequest, Never>? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.id = id
        self.state = state
        self.config = config
        self.scrollRequestPublisher = scrollRequestPublisher
        self.content = content()
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator(
            id: id,
            state: state,
            config: config
        )
    }
    
    func makeUIView(context: Context) -> UIScrollView {
        let scrollView = UIScrollView()
        scrollView.delegate = context.coordinator
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.alwaysBounceHorizontal = true
        scrollView.decelerationRate = config.decelerationRate
        
        if config.contentInsetAdjustmentNever {
            scrollView.contentInsetAdjustmentBehavior = .never
        }
        
        let hostingViewController = UIHostingController(rootView: content)
        hostingViewController.view.backgroundColor = .clear
        hostingViewController.view.translatesAutoresizingMaskIntoConstraints = false
        
        scrollView.addSubview(hostingViewController.view)
        context.coordinator.hostingViewController = hostingViewController
        context.coordinator.scrollView = scrollView
        
        NSLayoutConstraint.activate([
            hostingViewController.view.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            hostingViewController.view.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            hostingViewController.view.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            hostingViewController.view.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            hostingViewController.view.heightAnchor.constraint(equalTo: scrollView.frameLayoutGuide.heightAnchor)
        ])
        
        if let publisher = scrollRequestPublisher {
            context.coordinator.scrollRequestCancellable = publisher.sink { [weak coordinator = context.coordinator] request in
                guard let coordinator = coordinator else {
                    return
                }
                coordinator.executeScrollRequest(request, config: config)
            }
        }
        
        context.coordinator.contentSizeObservation = scrollView.observe(\.contentSize, options: [.new]) { [weak coordinator = context.coordinator] scrollView, _ in
            guard let coordinator = coordinator else { return }
            if let pending = coordinator.pendingScrollRequest, scrollView.contentSize.width > 0 {
                coordinator.executeScrollRequest(pending, config: config)
                coordinator.pendingScrollRequest = nil
            }
        }
        
        return scrollView
    }
    
    func updateUIView(_ scrollView: UIScrollView, context: Context) {
        if let hostingViewController = context.coordinator.hostingViewController {
            hostingViewController.rootView = content
            hostingViewController.view.invalidateIntrinsicContentSize()
        }

        if scrollView.isDragging || scrollView.isDecelerating || scrollView.isTracking {
            return
        }

        if state.currentlyScrollingScrollViewID == id { return }

        context.coordinator.config = config

        let maxOffset = max(1, scrollView.contentSize.width - scrollView.bounds.width)

        let screenScale = UIScreen.main.scale
        let targetXRaw = clamp(state.offsetPercent, 0, 1) * maxOffset
        let targetX = (targetXRaw * screenScale).rounded() / screenScale

        let epsilon = 1.0 / screenScale
        if abs(scrollView.contentOffset.x - targetX) > epsilon {
            scrollView.setContentOffset(CGPoint(x: targetX, y: 0), animated: false)
        }
    }
    
    private static func offsetX(forIndex index: Int, in scrollView: UIScrollView, config: Config) -> CGFloat {
        let actualItemCount = Int((scrollView.contentSize.width / max(config.step, 1)).rounded())
        let maxIndex = max(0, actualItemCount - 1)
        
        let idx = clamp(CGFloat(index), 0, CGFloat(maxIndex))
        let rawOffsetX = idx * max(config.step, 1)
        let maxOffset = max(0, scrollView.contentSize.width - scrollView.bounds.width)
        let clampedOffsetX = clamp(rawOffsetX, 0, maxOffset)
        
        return clampedOffsetX
    }
    
    private func offsetX(forIndex index: Int, in scrollView: UIScrollView) -> CGFloat {
        Self.offsetX(forIndex: index, in: scrollView, config: config)
    }
    
    final class Coordinator: NSObject, UIScrollViewDelegate {
        let id: UUID
        var state: SyncedScrollState
        var config: Config
        
        weak var scrollView: UIScrollView?
        var hostingViewController: UIHostingController<Content>?
        var scrollRequestCancellable: AnyCancellable?
        var contentSizeObservation: NSKeyValueObservation?
        var pendingScrollRequest: ViewModel.ScrollRequest?
        
        init(id: UUID, state: SyncedScrollState, config: Config) {
            self.id = id
            self.state = state
            self.config = config
        }
        
        func executeScrollRequest(_ request: ViewModel.ScrollRequest, config: Config) {
            guard let scrollView = scrollView else {
                return
            }
            
            if scrollView.contentSize.width > 0 {
                let x = SyncedHorizontalScrollView.offsetX(forIndex: request.targetIndex, in: scrollView, config: config)
                scrollView.setContentOffset(CGPoint(x: x, y: 0), animated: request.animated)
            } else {
                pendingScrollRequest = request
            }
        }
        
        func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
            state.currentlyScrollingScrollViewID = id
        }
        
        private var lastScrollUpdate: Date = .distantPast
        private let scrollUpdateInterval: TimeInterval = 1.0 / 60.0  // 60 FPS max
        
        func scrollViewDidScroll(_ scrollView: UIScrollView) {
            let now = Date()
            guard now.timeIntervalSince(lastScrollUpdate) >= scrollUpdateInterval else { return }
            lastScrollUpdate = now
            
            let maxOffset = max(1, scrollView.contentSize.width - scrollView.bounds.width)
            let progress = clamp(scrollView.contentOffset.x / maxOffset, 0, 1)
            
            if config.publishesPageFloat {
                let rawOffsetX = scrollView.contentOffset.x / max(config.step, 1)
                DispatchQueue.main.async {
                    self.config.scrollOffsetUpdate?(rawOffsetX)
                }
            }
            
            DispatchQueue.main.async {
                self.state.offsetPercent = progress
            }
        }
        
        func scrollViewDidLayoutSubviews(_ scrollView: UIScrollView) {
            if let pending = pendingScrollRequest, scrollView.contentSize.width > 0 {
                let x = SyncedHorizontalScrollView.offsetX(forIndex: pending.targetIndex, in: scrollView, config: config)
                scrollView.setContentOffset(CGPoint(x: x, y: 0), animated: pending.animated)
                pendingScrollRequest = nil
            }
        }
        
        func scrollViewWillEndDragging(
            _ scrollView: UIScrollView,
            withVelocity velocity: CGPoint,
            targetContentOffset: UnsafeMutablePointer<CGPoint>
        ) {
            let proposedX = targetContentOffset.pointee.x
            let raw = proposedX / max(config.step, 1)
            
            let idx: CGFloat = velocity.x > 0 ? ceil(raw) : floor(raw)
            let maxIdx = CGFloat(max(0, config.itemCount - 1))
            let clampedIdx = clamp(idx, 0, maxIdx)
            
            let newX = clampedIdx * max(config.step, 1)
            targetContentOffset.pointee.x = newX
        }
        
        func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
            finish(scrollView)
        }
        
        func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
            if !decelerate {
                finish(scrollView)
            }
        }
        
        func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) {
            finish(scrollView)
        }
        
        private func finish(_ scrollView: UIScrollView) {
            state.currentlyScrollingScrollViewID = nil
            
            let idx = (scrollView.contentOffset.x / max(config.step, 1)).rounded()
            let actualItemCount = Int((scrollView.contentSize.width / max(config.step, 1)).rounded())
            let maxIndex = max(0, actualItemCount - 1)
            let finalIndex = Int(clamp(idx, 0, CGFloat(maxIndex)))
            
            DispatchQueue.main.async {
                self.config.onIndexChanged?(finalIndex)
            }
        }
    }
}

@inline(__always)
func clamp<T: Comparable>(_ x: T, _ a: T, _ b: T) -> T { min(max(x, a), b) }

func carouselScale(for index: Int, page: CGFloat, maxScale: CGFloat = 1.0, minScale: CGFloat = 0.88) -> CGFloat {
    let d = abs(CGFloat(index) - page)
    let t = clamp(1 - d, 0, 1)
    return minScale + (maxScale - minScale) * t
}
