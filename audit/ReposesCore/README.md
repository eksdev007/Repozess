# ReposesCore Audit

## Scope

Reviewed `Packages/ReposesCore/Package.swift`, both source targets, and the single test target. The package currently exposes two small libraries:

- `ReposesGeometry`: `CanvasViewport`
- `ReposesWorkspaceModel`: `FileTreeNode`

`swift test --package-path Packages/ReposesCore` passes, but coverage is minimal.

## Current Shape

- The manifest cleanly splits geometry and workspace-model concerns into separate products with no external dependencies.
- The public API surface is intentionally small: one value type per target.
- The package is closer to a seed module than a mature shared core; the abstractions are lightweight and largely data-only.

## Findings

### Correctness and API semantics

- `CanvasViewport.logicalOrigin` is stored and compared in `isApproximatelyEqual`, but none of the viewport transforms use it (`Sources/Geometry/CanvasViewport.swift:6`, `34-49`, `61-65`). That creates an abstraction leak: callers can assume origin matters to geometry when the implementation currently ignores it.
- `CanvasViewport.worldVisibleRect()` offsets only `visibleRect.origin` by the document center and leaves the size unchanged (`Sources/Geometry/CanvasViewport.swift:41-49`). `zoomScale` is also ignored there. If `visibleRect` is meant to be screen-space or zoomed-space, this result is incomplete or misleading.
- `hasValidVisibleRect` requires positive `documentSize` in addition to a positive `visibleRect` (`Sources/Geometry/CanvasViewport.swift:27-32`). That is defensible, but it couples viewport validity to document metadata and may suppress useful intermediate states during loading or empty-document flows.
- `FileTreeNode.node(matching:)` uses recursive depth-first traversal (`Sources/WorkspaceModel/FileTreeNode.swift:44-59`). It is correct for small trees, but unbounded recursion is a risk for very deep hierarchies and gives no cycle protection if malformed trees are ever constructed in memory.

### Optimization opportunities

- `FileTreeNode.node(matching:)` standardizes URLs on every recursive comparison (`Sources/WorkspaceModel/FileTreeNode.swift:45`). For repeated lookups on large trees, a normalized identifier cached at construction time or an indexed lookup map would be cheaper.
- `symbolName` is a hard-coded extension switch (`Sources/WorkspaceModel/FileTreeNode.swift:23-41`). That is fine at this size, but it will become brittle as supported file types grow. A table-backed mapping or shared icon policy would scale better.

### Testing gaps

- The only test asserts `CanvasViewport.empty` defaults (`Tests/ReposesCoreTests/ReposesCoreSmokeTests.swift:7-13`).
- There are no tests for `worldPoint`, `worldVisibleRect`, approximate equality, URL matching behavior, display-name derivation, or icon classification.
- `ReposesWorkspaceModel` currently has no direct test coverage.

## Recommendations

1. Clarify `CanvasViewport` semantics: either incorporate `logicalOrigin` and `zoomScale` into world-space conversion or remove/rename fields that are not part of the active model.
2. Add focused tests around coordinate conversion edge cases, tolerance behavior, URL normalization, and directory/package/file icon mapping.
3. Decide whether `FileTreeNode` is intended for rendering only or for heavy lookup. If lookup matters, add a non-recursive/indexed search path before tree sizes grow.
4. Document the exposed features explicitly in code comments or package docs. Right now the package surface is small enough that unclear semantics are a larger risk than implementation complexity.

## Overall

`ReposesCore` is clean and easy to read, but it is still foundational rather than robust. The main concern is not complexity; it is ambiguity. `CanvasViewport` exposes more state than it currently uses, and the test suite is too thin to lock down intended behavior before more packages depend on it.
