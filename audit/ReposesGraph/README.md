# ReposesGraph

## Gist

`ReposesGraph` is the semantic interpretation layer. It takes repository entities and relations from the indexer, turns them into graphable nodes, curates large graphs into something navigable, and projects multiple lenses over the same underlying data. The feature set is strong, but the core model and curation logic have grown large enough that maintainability is now the main risk.

## Correctness

- The target split is coherent: semantic model, graph projection/query logic, and workspace graph entrypoint each have a clear role.
- `EntityQueryEngine` handles lens-specific filtering, search expansion, scope filtering, and node summarization in a way that matches the rest of the UI.
- `CuratedGraphPipeline` explicitly prioritizes hierarchy correctness over raw edge volume. Deduplication, parent selection, sibling grouping, and ancestor preservation are all good product decisions.
- Test coverage is broad. The package exercises curated hierarchy behavior, search behavior, SDK concept surfacing, semantic node summarization, and builder determinism.

## Pitfalls

- `SemanticGraph.swift` is 4,575 lines and `CuratedGraphPipeline.swift` is 1,332 lines. Those files now carry too many responsibilities: graph schema, parsing/formatting helpers, layout/projection helpers, and curation heuristics.
- Many graph decisions are heuristic rather than canonical. Lens classification, badge generation, parent scoring, and curated grouping all encode product taste directly in code, which is useful but brittle.
- `EntityQueryEngine` falls back from exact identity to ancestor lifting and string search over signatures/evidence. That improves recall, but it can blur why a node appeared in a lens.
- `WorkspaceGraphBuilder` is intentionally tiny, but it duplicates file collection and manifest-building logic already present in `ReposesIndexing`. That duplication is small now, but it is still duplication at a package seam.

## Optimization Opportunities

- Move classification tables and scoring heuristics into smaller policy types or data tables so changes do not require editing thousand-line files.
- Reuse pre-indexed lookup structures from `RepositoryIndex` rather than repeatedly filtering arrays during graph construction and query work.
- Unify shared “scope to swift files / build manifest” logic with the indexing package so the workspace builder does not maintain its own parallel path.

## Abstractions

- The public graph vocabulary is good: lenses, presentation modes, node/edge kinds, emphasis, and projections are explicit and reusable.
- The package shines when transforming lower-level facts into explainable semantic surfaces.
- The weak point is internal abstraction granularity. The model is good; the implementation units are too coarse.

## Features Covered

- semantic node and edge modeling for repository exploration
- multiple graph lenses: overview, SwiftUI, protocols, concurrency, dependencies
- curated containment-style graph generation for dense repositories
- search-aware graph filtering and focus selection
- semantic node summaries for declarations, properties, methods, and badges
