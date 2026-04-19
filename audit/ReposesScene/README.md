# ReposesScene Audit

## Scope

Audited `Packages/ReposesScene` by reading:

- `Packages/ReposesScene/Package.swift`
- `Packages/ReposesScene/Sources/SceneComposition/SemanticCanvasScene.swift`
- `Packages/ReposesScene/Tests/ReposesSceneTests/SemanticCanvasSceneTests.swift`

Verification: `swift test --package-path Packages/ReposesScene` passes.

## Current Surface

`ReposesScene` is a small geometry/composition package with one public implementation file. It exposes:

- `SemanticCanvasCardMetrics` for card sizing and world rect computation.
- `SemanticCanvasScene` for node/edge snapshots, bounds, hit testing, and viewport culling.
- `SemanticCanvasSceneBuilder` for converting a `SemanticGraphProjection` into render-ready scene data.

The implementation is cohesive and easy to follow. Geometry helpers are local/private, which keeps the public surface tight.

## What Looks Correct

- Edge endpoints are projected onto card boundaries rather than card centers, which avoids obvious connector overlap.
- Culling keeps the focus node visible and also retains endpoint nodes for edges that intersect the viewport, so edge-only visibility does not orphan lines.
- Hit testing prioritizes higher emphasis cards when rectangles overlap.
- Focus-card sizing adapts to some content length and clamps card scale to a sane range.

## Main Pitfalls

- `SemanticCanvasSceneBuilder.build` assumes unique node IDs. `Dictionary(uniqueKeysWithValues:)` will trap on duplicates instead of failing gracefully or reporting invalid projection data.
- Missing edge endpoints are silently dropped in `makeEdgeItem`. That is safe for rendering, but it hides projection/data integrity issues and can make graph loss hard to diagnose.
- Hit testing order is partly tied to input order for equal-emphasis overlaps. If projection ordering is unstable, selection can become unstable too.
- Focus card sizing is heuristic and string-length based. It only samples the first two declarations/properties/methods and ignores other fields such as badges, evidence, or any future richer text. That makes clipping/layout drift likely as the card design evolves.

## Optimization / Abstraction Notes

- `nodeItem(id:)` and `hitTestNode(at:)` are linear scans. Fine for small graphs, but repeated lookups or large canvases would benefit from an index and possibly spatial partitioning.
- `culled` is also linear over all nodes and edges on every call. That is acceptable today, but continuous panning/zooming with large projections will put pressure on it.
- Scene building, geometry policy, and sizing heuristics are all in one file. Still manageable now, but splitting sizing/edge geometry from scene assembly would make future tuning safer and easier to test in isolation.

## Testing Gaps

Current tests cover five important happy paths, but they do not cover:

- duplicate node IDs / malformed projections
- silent edge dropping when nodes are missing
- `cardScale` clamping and extreme content lengths
- label visibility thresholds (`label`, `weight`, emphasis)
- `worldBounds` / `nodeWorldBounds`
- degenerate overlap cases where source and target centers coincide
- any performance characteristics

## Conclusion

The package is correct enough for its current narrow role and the existing tests match the main intended behavior. The biggest risks are implicit assumptions: unique IDs, silently discarded invalid edges, and sizing/hit-testing behavior that may become unstable as graph density and card richness increase.
