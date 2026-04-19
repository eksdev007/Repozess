# ReposesCanvasEngine Audit

## Scope

Reviewed `Package.swift`, the `CanvasModel` and `CanvasRendering` sources, and `Tests/ReposesCanvasEngineTests/CanvasEngineTests.swift`.

## Snapshot

`ReposesCanvasEngine` is a macOS-only split package with a clear separation between scene/model shaping (`ReposesCanvasModel`) and AppKit/SwiftUI rendering (`ReposesCanvasRendering`). The current implementation is coherent and the core math paths are exercised by tests, but the rendering layer remains stateful, monolithic, and only lightly protected against large-scene and export edge cases.

## What Looks Strong

- Camera math is straightforward and well covered: anchored zoom, fit-to-rect, viewport derivation, reveal logic, and label selection all have direct tests.
- Snapshot culling is pragmatic: it preserves focused nodes, incident endpoints, and nearby edges, which should reduce layer churn at normal zoom levels without breaking graph continuity.
- Texture generation has a useful abstraction boundary. `CanvasSnapshotCache` isolates SwiftUI snapshotting from view code and keys entries by texture identity, scale bucket, and color scheme.
- The public surface is intentionally small: `CanvasEngineView` for embedding and `CanvasExportRegistry` for export access. That makes adoption simple.

## Pitfalls / Correctness Risks

- `CanvasExportRegistry.shared` stores a single weak `sceneView`. Multiple canvases in one process would race for the global export target, so exports are effectively process-global rather than instance-scoped.
- `CanvasEngineView.update` can skip a refresh when only `scene` content changes but `contentToken` does not. Correctness depends on callers maintaining token discipline.
- `CanvasSnapshotCache` only supports full invalidation. Long sessions with many unique card configurations / zoom buckets / appearance changes can accumulate textures until a manual invalidation point.
- `exportFullGraphSVGData()` emits PNG-backed `<image>` nodes, not vector cards/labels. The output is SVG-shaped but not truly scalable vector content.
- Full-graph export uses `node.worldRect` for card placement while on-screen hit testing and reveal logic use `effectiveWorldRect` based on rendered texture size. If rendered card size drifts from world rect assumptions, export/layout parity can drift too.

## Optimization / Design Opportunities

- `CanvasSceneView` is doing too much: input handling, camera state, culling, layer lifecycle, rendering policy, export, and hover/focus presentation. Splitting export and presentation-state logic out of the view would improve testability.
- Culling, visible-label selection, and render-snapshot caching are all array/filter based. Large graphs should use spatial indexing rather than repeated full scans.
- Snapshot rebuilds are driven by coarse tokens plus snapshot scale changes. Incremental invalidation per node/edge or per texture key would avoid full scene snapshot rebuilds for small changes.
- The Metal grid is isolated and cheap, but cards/labels/edges are still CPU/layer driven. If scene sizes grow meaningfully, the bottleneck will be CALayer management and SwiftUI snapshot generation rather than the grid.

## Testing Gaps

- Good coverage exists for model/math helpers, culling, label prioritization, and snapshot cache scale bucketing.
- There is little direct coverage for `CanvasSceneView` behavior: update token semantics, focus reveal flows, pause/resume behavior, hover selection, export correctness, and the single-registry export model are currently untested.
- No stress or regression tests cover large scene counts, memory growth in the texture cache, or export size limits.

## Exposed Features Today

- Interactive macOS canvas embedding via `CanvasEngineView`.
- Pan, pinch zoom, fit, center, focus reveal, hover highlight, selection, and context-selection flows.
- Metal-rendered background grid plus CALayer-based node, edge, and label composition.
- Raster viewport export (`PNG`/`NSImage`) and full-graph export (`PNG` and PNG-embedded `SVG`).

## Conclusion

The package is already useful and the core math/render snapshot logic is in decent shape. The main issues are architectural concentration inside `CanvasSceneView`, reliance on caller-managed tokens for correctness, and export/cache behavior that will become more fragile as scene size and canvas count grow.
