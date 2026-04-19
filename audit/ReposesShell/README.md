# ReposesShell

## Gist

`ReposesShell` is the application package: preferences, workspace state, export services, app entry scenes, and the bulk of the macOS UI live here. It is feature-rich and test-backed, but it is also the package where orchestration, UI behavior, async loading, and presentation heuristics are most tightly coupled.

## Correctness

- The package boundaries are thoughtful at the target level: support, feature/state, UI, export, and app entry are separated.
- `WorkspaceState` coordinates workspace loading, selection, graph caching, floor snapshots, and search debouncing in one place, which keeps behavior consistent across the app.
- Async workspace loading is structured defensively: request IDs prevent stale loads from applying, indexing progress is pumped back to the main actor, and background work is detached from UI state.
- The package has meaningful test coverage around inspector context building, export generation, start-window behavior, and floor overview transitions. Root-level tests extend that coverage for `WorkspaceState`.

## Pitfalls

- `WorkspaceState.swift` is 1,406 lines, and the main UI files are also large (`CanvasStageView.swift` 1,185 lines, `GraphChromeOverlays.swift` 1,055 lines, `WorkspaceShellView.swift` 526 lines). This package is carrying too much behavior per file.
- `WorkspaceState` owns domain state, async orchestration, graph caching, floor-management, snapshotting, camera behavior, and presentation preferences. It has too many responsibilities for one type.
- Several caching layers are hand-rolled tuples keyed by custom structs. That is pragmatic, but the invalidation surface is broad and easy to regress as new state is added.
- The package mixes product logic and visual logic heavily. For example, floor concepts, overlay lens merging, minimap math, and diagnostic controls are spread across UI-heavy files instead of narrower controllers/helpers.
- There are a few deliberate escape hatches: `WorkspaceLoadSnapshot` is `@unchecked Sendable`, and background tasks plus manual request IDs are doing work that actor-isolated loaders or service types could own more explicitly.

## Optimization Opportunities

- Break `WorkspaceState` into smaller collaborators: workspace loading/indexing, graph presentation/cache management, and floor/camera state are the clearest seams.
- Extract layout/math-heavy code from `CanvasStageView` and `GraphChromeOverlays` into pure helpers so more of the behavior can be unit tested without UI scaffolding.
- Centralize cache invalidation rules rather than rebuilding similar keys for semantic graphs, projections, overview overlays, and canvas scenes independently.
- Add targeted tests for cancellation and stale-request behavior in workspace opening, since that is one of the more failure-prone paths.

## Abstractions

- The target graph is good: app support vs feature logic vs UI vs export is the right direction.
- `InspectorContextModel` shows the intended style: it converts state into a UI-ready view model without leaking UI concerns back into the graph/index layers.
- The package would benefit from applying that same boundary discipline to `WorkspaceState` and the largest UI surfaces.

## Features Covered

- workspace opening, refresh, selection, and recents
- graph lens switching, searching, scoped navigation, and focus management
- floor-based overview/presentation system with snapshot restoration
- shell UI: split view, canvas stage, inspector, overlays, settings, welcome flow
- export surfaces for canvas, Mermaid, and assistant context composition
