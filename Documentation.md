# Project Documentation (Sessions / Synced Horizontal Scroll)

Date: 2026-02-02

## 1. Purpose

`SessionsScreen` displays a sequence of sessions as a card carousel with a bottom number strip. Two horizontal scroll views are synchronized: scrolling the cards moves the number strip and vice versa. Progress is persisted locally: tapping **Did It** marks a session as completed, and on the next launch the app opens the **next** (not-yet-completed) session relative to the last completed one.

Files covered in this document:

- `SyncedHorizontalScrollView.swift` — `UIScrollView` wrapper for SwiftUI + multi-scroll synchronization through a shared state.
- `SessionsScreen.swift` — SwiftUI screen: card carousel, number strip, header, wiring user events into the ViewModel.
- `SessionListViewModel.swift` — ViewModel: loads sessions, tracks selected index, handles **Did It**, owns `State`.
- `SessionsService.swift` — service: loads `sessions.json` (bundle), persists/reads progress (UserDefaults), computes “next session” index.

## 2. Components and Responsibilities

### 2.1 `SessionsService`

**Role:** data source + single point of truth for reading/writing completion progress.

**Storage and queues:**
- `sessionsStorage: [Session]` — in-memory session array.
- UserDefaults key `completed_sessions` — stores `Set<Int>` of completed indices as `Data` (JSON-encoded).
- `workQueue` — serial queue to make service state thread-safe (`sessionsStorage` and UserDefaults).
- `callbackQueue` — queue for completion callbacks (defaults to `.main`).

**Public API:**
- `updateSessions(completion:)`  
  Loads `sessions.json` from the app bundle (`Bundle.main.url(forResource: "sessions", withExtension: "json")`), decodes `SessionsPayload`, stores `payload.array` into `sessionsStorage`.
- `markSessionCompleted(sessionIndex:completion:)`  
  Reads `completed` from UserDefaults, inserts the index, writes it back.
- `initialSessionIndex()`  
  Returns the index that should be opened on app launch (logic: take `completed.max()` and jump to `nextSessionIndex(after:)`; if nothing is completed — `0`).
- `nextSessionIndex(after:)`  
  Finds the nearest **not completed** session after `currentIndex` with a circular search (from `currentIndex + 1` to the end, then from `0` to `currentIndex`). If everything is completed — returns `total - 1`.

**Important constraint:** `nextSessionIndex(after:)` has a comment that it should be called only from `workQueue` (it reads `sessionsStorage` without internal synchronization).

### 2.2 `SessionListViewModel`

**Role:** binds UI and `SessionsService`.

Annotated with `@MainActor`, so all `@Published state` updates happen on the main thread.

`State`:
- `sessions: [Session]`
- `completed: Set<Int>`
- `selectedIndex: Int`
- `errorMessage: String?`

Methods:
- `load()`  
  Calls `service.updateSessions`, then on success builds `state`:
  - `sessions = service.sessions`
  - `completed = service.completedSessionIndices`
  - `selectedIndex = service.initialSessionIndex()`
- `didSelectIndex(_:)`  
  Updates `state.selectedIndex` (only if the index is valid).
- `didTapDidIt(sessionIndex:)`  
  Sets `state.selectedIndex = sessionIndex`, calls `service.markSessionCompleted`.  
  On success updates only `state.completed` from `service.completedSessionIndices` (creates a local copy of `state`, changes `completed`, assigns back).

### 2.3 `SyncedHorizontalScrollView` + `SyncedScrollState`

**Role:** shared synchronization mechanism for multiple `UIScrollView`s through a normalized offset percentage, plus support for “programmatic scroll to index”.

`SyncedScrollState` (`ObservableObject`, `@MainActor`):
- `offsetPercent: CGFloat` — main synchronization signal (0…1).
- `currentlyScrollingScrollViewID: UUID?` — lock to prevent `updateUIView` from “fighting” the active scroll view.
- `selectedIndex: Int` — index computed on “finish” (after scrolling ends).
- `carouselPage: CGFloat` — fractional page position (used for card scaling).
- `scrollUpdate: ScrollUpdate?` — a one-shot request for programmatic scrolling:
  - `targetIndex: Int`
  - `animated: Bool`

`SyncedHorizontalScrollView<Content: View>` (`UIViewRepresentable`):
- Creates a `UIScrollView`, embeds a `UIHostingController(rootView: content)` inside `contentLayoutGuide`, pins height to `frameLayoutGuide.heightAnchor`.
- In `updateUIView`:
  1) updates the hosting controller’s `rootView`;
  2) if `state.currentlyScrollingScrollViewID == id` — returns early (does not adjust the active scroll view);
  3) if `state.scrollUpdate` exists:
     - clears it via `DispatchQueue.main.async` (so the request is one-shot),
     - after `0.05s` calls `setContentOffset` to the calculated `x` (animated per request);
  4) always tries to sync `contentOffset.x` to `targetX` computed from `state.offsetPercent`.

`Coordinator` (`UIScrollViewDelegate`):
- `scrollViewWillBeginDragging`: marks the active scroll view: `state.currentlyScrollingScrollViewID = id`.
- `scrollViewDidScroll`:
  - computes `progress = contentOffset.x / maxOffset` → publishes `state.offsetPercent = progress` (on main async),
  - if `publishesPageFloat == true`, publishes fractional page `contentOffset.x / step` through `config.scrollOffsetUpdate`.
- `scrollViewWillEndDragging`:
  - snaps `targetContentOffset` to the nearest index, choosing `ceil` or `floor` based on `velocity.x`.
- `finish(_:)` (called by `scrollViewDidEndDecelerating`, `scrollViewDidEndDragging(!decelerate)`, `scrollViewDidEndScrollingAnimation`):
  - clears `currentlyScrollingScrollViewID`,
  - computes the centered index (`(contentOffset.x + width*0.5) / step`).rounded(),
  - updates `state.selectedIndex` and calls `selectedIndexUpdate?(i)` (by default writes into `state.selectedIndex`),
  - clears `state.scrollUpdate`.

### 2.4 `SessionsScreen`

**Role:** composes the UI, subscribes to ViewModel and shared scroll state.

State:
- `@StateObject scrollState = SyncedScrollState()`
- `@StateObject viewModel = SessionListViewModel(service: SessionsService())`
- `carouselID`, `numbersID` — `UUID`s for the two `SyncedHorizontalScrollView` instances.

Key parts:
- `.onAppear { viewModel.load() }`
- `.onChange(of: viewModel.state)`:
  - if `scrollState.selectedIndex != state.selectedIndex`,
    then set `scrollState.selectedIndex = state.selectedIndex` and
    `scrollState.scrollUpdate = .init(targetIndex: state.selectedIndex, animated: false)`
  This performs a programmatic scroll to `initialSessionIndex()` after loading, and keeps UI in sync when ViewModel changes `selectedIndex`.

## 3. Data Flow

### 3.1 Screen launch

1) `SessionsScreen.onAppear` → `viewModel.load()`
2) `SessionListViewModel.load()` → `service.updateSessions()`
3) `SessionsService.updateSessions()`:
   - reads `sessions.json` from the bundle,
   - decodes `SessionsPayload`,
   - stores the array into `sessionsStorage`.
4) ViewModel on `.success`:
   - fills `state.sessions`,
   - reads `state.completed` from the service,
   - computes `state.selectedIndex = service.initialSessionIndex()`.
5) `SessionsScreen.onChange(of: viewModel.state)`:
   - sets `scrollState.scrollUpdate` to `targetIndex = selectedIndex`.
6) Both scroll views receive the request and scroll to the needed index (coordinated via shared `scrollState`).

### 3.2 User scrolls the card carousel

1) User drags the carousel (`SyncedHorizontalScrollView` with `carouselID`)
2) `Coordinator.scrollViewWillBeginDragging` → `currentlyScrollingScrollViewID = carouselID`
3) `scrollViewDidScroll`:
   - publishes `offsetPercent` → the number strip will compute `targetX` in `updateUIView` and move.
   - publishes `carouselPage` (via `scrollOffsetUpdate`) → used for card `scaleEffect`.
4) `finish()` after end:
   - computes `selectedIndex` by the centered card,
   - writes it into `scrollState.selectedIndex`.
5) Number strip highlights the current number using `scrollState.selectedIndex`.

### 3.3 User taps a number in the bottom strip

1) `onTapGesture` on a number:
   - `viewModel.didSelectIndex(index)`
   - `scrollState.selectedIndex = index`
   - `scrollState.scrollUpdate = .init(targetIndex: index, animated: true)`
2) Both scroll views receive the request → `setContentOffset` to that index.

### 3.4 User taps **Did It** on a card

1) `onDidIt` callback in `SessionCard` → `viewModel.didTapDidIt(sessionIndex:)`
2) ViewModel:
   - sets `state.selectedIndex = sessionIndex`
   - calls `service.markSessionCompleted(sessionIndex:)`
3) Service:
   - adds the index to `completed_sessions` (UserDefaults)
4) ViewModel on success:
   - updates `state.completed`
5) On the next launch `initialSessionIndex()` picks `nextSessionIndex(after: lastCompleted)`.

## 4. Algorithms and Calculations

### 4.1 Synchronization via `offsetPercent`

`offsetPercent` is a normalized 0…1 progress across the horizontal content:
- `maxOffset = max(1, contentSize.width - bounds.width)`
- `progress = clamp(contentOffset.x / maxOffset, 0, 1)`

Other scroll views compute their target x as:
- `targetX = clamp(offsetPercent, 0, 1) * maxOffset`

If the current offset differs by more than `0.5` px, the wrapper applies `setContentOffset(..., animated: false)`.

### 4.2 Snapping to “pages” (indices)

In `scrollViewWillEndDragging`:
- `raw = proposedX / step`
- if `velocity.x > 0` → `ceil(raw)`, else `floor(raw)`
- clamp to `0...itemCount-1`
- `targetContentOffset.x = idx * step`

### 4.3 Computing the selected index

In `finish()`:
- `contentCenterX = contentOffset.x + bounds.width * 0.5`
- `idx = (contentCenterX / step).rounded()`
- clamp to `0...itemCount-1`

### 4.4 Choosing the “next session” on launch

`initialSessionIndex()`:
- if no sessions → `0`
- if no completed sessions → `0`
- else `nextSessionIndex(after: lastCompleted)`

`nextSessionIndex(after:)`:
- first searches for an uncompleted session after `currentIndex` until the end,
- then searches from `0` up to `currentIndex`,
- if everything is completed (or `total == 1`) — returns `total - 1`.

## 5. Integration Points (what to change where)

1) **Session data**  
   `SessionsService.updateSessions()` expects `sessions.json` in the bundle and `SessionsPayload` with field `array`.

2) **Progress persistence**  
   UserDefaults key: `completed_sessions`. Format: JSON-encoded `Set<Int>`.

3) **Programmatic scrolling**  
   To scroll to an index, set `scrollState.scrollUpdate = ScrollUpdate(targetIndex:animated:)`.  
   All scroll views that share the same `scrollState` will react to the request.

4) **Selection / highlighting**  
   UI highlighting uses `scrollState.selectedIndex`.  
   ViewModel selection is stored in `state.selectedIndex`, and UI sync is done via `.onChange(of: viewModel.state)`.

5) **Carousel visual effects (scaling)**  
   `carouselPage` is published via `publishesPageFloat + scrollOffsetUpdate`.  
   Card scaling is computed by `carouselScale(for:page:maxScale:minScale:)`.

## 6. Current Implementation Limitations

- In `SessionsScreen`, scrolling the carousel does not directly update `viewModel.state.selectedIndex` (it updates `scrollState.selectedIndex`). Currently this does not break the header because the header reads from `scrollState`, but the ViewModel “doesn’t know” about the scroll until the user taps a number or **Did It**.
- `SyncedHorizontalScrollView.updateUIView` always synchronizes offset using `offsetPercent`, even right after a `scrollUpdate`. A `> 0.5` px threshold reduces jitter, but edge cases are possible if `offsetPercent` does not match the requested index.
- The request handling in `updateUIView` uses a `0.05s` delay before calling `setContentOffset`. This affects the timing and is a technical workaround.

## 7. Quick “Where is what” Checklist

- Load `sessions.json`: `SessionsService.updateSessions`
- Persist completed indices: `SessionsService.readCompletedIndices / writeCompletedIndices` (`completed_sessions`)
- Initial index on launch: `SessionsService.initialSessionIndex` → `SessionListViewModel.load`
- Programmatic scroll: `scrollState.scrollUpdate`
- Synchronize two scroll views: `scrollState.offsetPercent` + each wrapper’s `updateUIView`
- Highlight current number: `scrollState.selectedIndex`
- Mark completed: `SessionListViewModel.didTapDidIt` → `SessionsService.markSessionCompleted`
