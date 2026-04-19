# ReposesIndexing

## Gist

`ReposesIndexing` is the repository ingestion layer: it resolves workspace scope, walks the file tree, caches repository indexes, and builds a rich SwiftSyntax-backed semantic index. The package already captures a useful amount of Swift/UI/concurrency semantics, but most of that capability is concentrated in one very large indexer file.

## Correctness

- The package split is sensible: model types, scope/scanning, and syntax indexing are separated at the target level.
- `RepositoryScopeResolver` and `FileTreeLoader` handle repo discovery, hidden/package skipping, and ignore rules well enough for local Swift workspaces.
- `RepositoryIndexStore` deduplicates concurrent builds for the same manifest and persists indexes to disk, which is the right behavior for repeated workspace opens.
- `SwiftSyntaxRepositoryIndexer` extracts more than declarations: it records evidence, annotations, signature relations, wrapper/state flow hints, concurrency signals, and SDK-backed synthetic entities. The graph-layer tests covering it are fairly strong.

## Pitfalls

- The package’s center of gravity is a 2,968-line `SwiftSyntaxRepositoryIndexer.swift`. It is feature-rich, but correctness is now tied to a single file that mixes AST walking, heuristics, relation synthesis, and string/regex fallbacks.
- Several detection paths are heuristic and text-based rather than semantic. The expression collector uses `trimmedDescription`, regex matching, and name normalization, which is practical but vulnerable to false positives and ambiguous symbols.
- `resolvePendingRelations` intentionally drops ambiguous matches instead of surfacing uncertainty. That avoids wrong edges, but it can silently under-model larger repos with repeated type names.
- `RepositoryIndexStore` is `@unchecked Sendable` and lock-based. It is likely fine in current use, but it pushes thread-safety responsibility onto discipline rather than the type system.
- Error handling in scanning and persistence is intentionally lossy (`try?` in several places). That keeps indexing resilient, but it also hides malformed ignore rules, cache corruption, and file-system edge cases.

## Optimization Opportunities

- Split `SwiftSyntaxRepositoryIndexer.swift` into focused collaborators: declaration collection, relation resolution, signal extraction, and SDK synthesis. That would lower review risk without changing behavior.
- Precompute lookup tables inside `RepositoryIndex` for `entity(id:)`, child lookups, and relation lookups. The current APIs repeatedly scan arrays, which is simple but can become expensive as indexes grow.
- Consider surfacing indexing diagnostics for ambiguous relations and ignored cache/persistence failures so the UI can report degraded fidelity instead of silently proceeding.

## Abstractions

- `RepositoryIndex`, `CodeEntity`, `CodeRelation`, and `StructuredEvidence` form a solid core contract for the rest of the app.
- The package models “why we know this” alongside the facts, which helps inspector and export features explain their output.
- The weakest abstraction is the indexer implementation boundary: most logic lives inside one file instead of a small set of explicit passes.

## Features Covered

- repository root discovery from files or folders
- ignore-aware file tree loading
- persistent repository index caching
- Swift declaration/member extraction
- relation extraction for structure, state flow, protocols, and concurrency
- synthetic Apple SDK concept modeling for common frameworks
