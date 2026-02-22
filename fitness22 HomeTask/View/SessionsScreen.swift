//
//  ContentView.swift
//  fitness22 HomeTask
//
//  Created by Dominika Poleschuk on 02/02/2026.
//

import SwiftUI
import UIKit

struct SessionsScreen: View {
    @StateObject private var scrollState = SyncedScrollState()
    @StateObject private var coordinator = ViewModel()
    
    @State private var showAlert = false
    
    private let carouselID = UUID()
    private let numbersID = UUID()
    
    // MARK: - Constants
    private enum Layout {
        static let headerTopPadding: CGFloat = 100
        static let carouselHeight: CGFloat = 340
        static let numbersBottomPadding: CGFloat = 18
        static let numbersHeight: CGFloat = 74
        static let cardWidthRatio: CGFloat = 0.7
        static let itemWidth: CGFloat = 44
        static let itemHeight: CGFloat = 44
        static let stripHeight: CGFloat = 48
        static let separatorWidth: CGFloat = 1
        static let maxScale: CGFloat = 1.0
        static let minScale: CGFloat = 0.88
    }

    var body: some View {
        ZStack {
            background
                .ignoresSafeArea()

            VStack(alignment: .center, spacing: 0) {
                header
                    .padding(.top, Layout.headerTopPadding)

                Spacer()

                carouselArea
                    .frame(height: Layout.carouselHeight)

                numbersStrip
                    .padding(.bottom, Layout.numbersBottomPadding)
            }
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .onAppear {
            coordinator.load()
        }
    }

    // MARK: - Background
    private var background: some View {
        GeometryReader { proxy in
            Image(coordinator.backgroundAssetName)
                .resizable()
                .scaledToFill()
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .bottom)
                .clipped()
                .ignoresSafeArea()
                .animation(.easeInOut(duration: 0.22), value: coordinator.backgroundAssetName)
        }
    }

    // MARK: - Header
    private var header: some View {
        VStack(alignment: .center, spacing: 8) {
            ZStack {
                HStack {
                    infoButton
                    Spacer()
                }
                VStack(spacing: 8) {
                    Text("MY PLAN")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(.black)

                    Rectangle()
                        .fill(Color.black.opacity(0.6))
                        .frame(width: 80, height: 1)

                    Text(coordinator.headerChapterTitle)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(.black)
                }
            }
            .padding(.horizontal, 18)

            Text(coordinator.headerPlanSubtitle)
                .font(.system(size: 16, weight: .semibold))
                .multilineTextAlignment(.center)
                .foregroundStyle(.black)
                .lineSpacing(2)
        }
    }

    private var infoButton: some View {
        HStack {
            Button {
                showAlert = true
            } label: {
                Image("plan_info")
                    .foregroundStyle(.white.opacity(0.6))
                    .frame(width: 36, height: 36)
            }
            .alert(isPresented: $showAlert) {
                Alert(
                    title: Text("Why are your kids arguing all the time?"),
                    message: Text("The programmer replies: \"Version conflict\""),
                    primaryButton: .default(Text("Meh..")),
                    secondaryButton: .cancel(Text("LOL"))
                )
            }
            Spacer()
        }
    }

    // MARK: - Carousel area
    private var carouselArea: some View {
        GeometryReader { geometry in
            let sessions = coordinator.sessions
            let containerWidth = geometry.size.width
            let cardWidth = containerWidth * Layout.cardWidthRatio
            let spacing: CGFloat = 0
            let sideInset = (containerWidth - cardWidth) / 2
            let step = cardWidth + spacing

            let config = SyncedHorizontalScrollView<AnyView>.Config(
                step: step,
                itemCount: coordinator.sessions.count,
                decelerationRate: .fast,
                publishesPageFloat: true,
                scrollOffsetUpdate: { [weak scrollState, weak coordinator] offset in
                    DispatchQueue.main.async {
                        scrollState?.carouselPage = offset
                        let newIndex = Int(offset.rounded())
                        if let coordinator = coordinator,
                           newIndex != coordinator.selectedIndex,
                           (0..<coordinator.sessions.count).contains(newIndex) {
                            coordinator.selectedIndex = newIndex
                        }
                    }
                }
            )

            SyncedHorizontalScrollView(
                id: carouselID,
                state: scrollState,
                config: config,
                scrollRequestPublisher: coordinator.scrollPublisher
            ) {
                AnyView(
                    HStack(spacing: spacing) {
                        ForEach(0..<sessions.count, id: \.self) { index in
                            let session = sessions[index]

                            SessionCard(
                                sessionNumber: index + 1,
                                difficultyImageName: session.difficulty.intensityImageName,
                                durationText: "\(session.length) min",
                                difficultyText: session.difficulty.rawValue,
                                quote: session.quote,
                                author: session.quoteAuthor,
                                onDidIt: {
                                    coordinator.completeSession(index)
                                }
                            )
                            .frame(width: cardWidth)
                            .scaleEffect(
                                carouselScale(
                                    for: index,
                                    page: scrollState.carouselPage,
                                    maxScale: Layout.maxScale,
                                    minScale: Layout.minScale
                                )
                            )
                        }
                    }
                    .padding(.horizontal, sideInset)
                    .padding(.vertical, 6)
                )
            }
            .opacity(coordinator.isInitialScrollDone ? 1.0 : 0.0)
        }
    }

    // MARK: - Numbers strip
    private var numbersStrip: some View {
        GeometryReader { geometry in
            let sessionsCount = coordinator.sessions.count
            let completedIndices = coordinator.completed

            let containerWidth = geometry.size.width
            let spacing: CGFloat = 0

            let sideInset = (containerWidth - Layout.itemWidth) / 2
            let step = Layout.itemWidth + Layout.separatorWidth + spacing

            let config = SyncedHorizontalScrollView<AnyView>.Config(
                step: step,
                itemCount: coordinator.sessions.count,
                decelerationRate: .fast,
                publishesPageFloat: false,
                scrollOffsetUpdate: nil
            )

            ZStack {
                SyncedHorizontalScrollView(
                    id: numbersID,
                    state: scrollState,
                    config: config,
                    scrollRequestPublisher: coordinator.scrollPublisher
                ) {
                    AnyView(
                        HStack(spacing: spacing) {
                            ForEach(0..<sessionsCount, id: \.self) { index in
                                NumberItem(
                                    number: index + 1,
                                    isSelected: index == coordinator.selectedIndex,
                                    isCompleted: completedIndices.contains(index)
                                )
                                .frame(width: Layout.itemWidth, height: Layout.itemHeight)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    coordinator.selectSession(index)
                                }

                                if index != sessionsCount - 1 {
                                    Rectangle()
                                        .fill(Color.gray.opacity(0.3))
                                        .frame(width: Layout.separatorWidth, height: Layout.itemHeight - 4)
                                }
                            }
                        }
                        .padding(.horizontal, sideInset)
                    )
                }
                .frame(height: Layout.stripHeight)
                .background(Color.black.opacity(0.6))

                Image("scroller_frame")
                    .resizable()
                    .frame(width: Layout.itemWidth, height: Layout.itemHeight + 16)
            }
        }
        .frame(height: Layout.numbersHeight)
    }
}
