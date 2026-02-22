//
//  TabBarView.swift
//  fitness22 HomeTask
//
//  Created by Dominika Poleschuk on 02/02/2026.
//

import Foundation
import SwiftUI

enum Tab: Hashable, CaseIterable {
    case sessions, library, milestones, more
    
    var title: String {
        switch self {
        case .sessions:
            return "My Plan"
        case .library:
            return "Library"
        case .milestones:
            return "Milestones"
        case .more:
            return "More"
        }
    }
    
    var iconSelected: String {
        switch self {
        case .sessions: 
            return "tab_bar_myplan_selected"
        case .library:
            return "tab_bar_library_selected"
        case .milestones:
            return "tab_bar_achievements_selected"
        case .more:
            return "tab_bar_more_selected"
        }
    }
    
    var iconUnselected: String {
        switch self {
        case .sessions:
            return "tab_bar_myplan_unselected"
        case .library:
            return "tab_bar_library_unselected"
        case .milestones:
            return "tab_bar_achievements_unselected"
        case .more:
            return "tab_bar_more_unselected"
        }
    }
}

struct TabBarView: View {

    @State private var selected: Tab = .sessions

    init() {
        Task { @MainActor in
            UITabBar.appearance().isHidden = true
        }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            TabView(selection: $selected) {
                SessionsScreen()
                    .tag(Tab.sessions)

                Text("Library")
                    .tag(Tab.library)

                Text("Milestones")
                    .tag(Tab.milestones)

                Text("More")
                    .tag(Tab.more)
            }

            CustomTabBar(selected: $selected)
        }
    }
}

private struct CustomTabBar: View {
    @Binding var selected: Tab

    var body: some View {
        HStack() {
            ForEach(Tab.allCases, id: \.self) { tab in
                Button {
                    selected = tab
                } label: {
                    VStack() {
                        Image(selected == tab ? tab.iconSelected : tab.iconUnselected)
                            .renderingMode(.original)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 40, height: 40)

                        Text(tab.title)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(selected == tab ? Color.black : Color.gray)
                            .padding(.top, -18)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
                }
            }
        }
        .padding(.horizontal, 12)
        .background(Color.white)
        .ignoresSafeArea(edges: .bottom)
    }
}

