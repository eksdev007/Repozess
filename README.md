<p align="center">
  <img src="repozess.icon/Assets/Image.png" alt="Repozess app icon" width="128">
</p>

# Repozess

Repozess is a macOS app for exploring Swift repositories as an explainable semantic graph.

It indexes a local codebase with SwiftSyntax, shapes the indexed data into investigation-focused graph slices, prepares an immutable scene, and renders that scene on a custom canvas inside a native SwiftUI shell.

The public product name is **Repozess**. Most Swift packages and modules use the shorter `Reposes` prefix internally.

## Screenshots

![Repozess semantic map](./screenshots/map.png)

| Sidebar navigation | Inspector context |
| --- | --- |
| ![Repozess sidebar navigation](./screenshots/sidebar.png) | ![Repozess inspector context](./screenshots/inspector.png) |

| Relationship bindings | Floor presets |
| --- | --- |
| ![Repozess relationship bindings](./screenshots/bindings.png) | ![Repozess floor presets](./screenshots/floors.png) |

## Status

Repozess is beta software. It is usable for local exploration of Swift repositories, but the graph model and presentation rules are still evolving.

Current strengths:

- Builds a semantic graph from local Swift source.
- Supports overview and focused graph projections.
- Provides SwiftUI/AppKit canvas rendering with zoom, pan, selection, and export paths.
- Includes package-level tests for the indexing, graph, scene, canvas, shell, and UI layers.

Known limitations:

- Swift is the only indexed language.
- Snippet highlighting is lightweight and heuristic, not a full syntax-highlighting engine.
- The app is distributed from source today; signed/notarized binary releases are not part of this repository yet.

## Package Graph

The repo follows this dependency chain:

`ReposesCore -> ReposesIndexing -> ReposesGraph -> ReposesScene -> ReposesCanvasEngine -> ReposesShell -> Reposes`

`RepoSessUI` is a separate presentation package and is only used by the presentation-facing layers.

## Packages

- `Packages/ReposesCore`
  Shared value types and cross-package primitives.
- `Packages/ReposesIndexing`
  Repository scope resolution, file tree loading, SwiftSyntax indexing, and index persistence.
- `Packages/ReposesGraph`
  Lens-aware semantic slicing, curated projection, and graph diagnostics.
- `Packages/ReposesScene`
  Layout-facing scene preparation and immutable scene snapshots.
- `Packages/ReposesCanvasEngine`
  Viewport math, gestures, caching, rendering coordination, and canvas interaction.
- `Packages/ReposesShell`
  SwiftUI shell, workspace coordination, window flow, settings, inspector, and exports.
- `Packages/RepoSessUI`
  Reusable semantic presentation components.

## Repository Layout

- `Sources/App`
  Thin app entry point only.
- `Sources/Launcher`
  App bundle launcher target.
- `Scripts/reposes`
  Local build, run, verify, and cleanup helper.
- `Tests/ReposesTests`
  Root integration coverage across the extracted stack.
- `audit`
  Current package-level implementation audits.

## Requirements

- macOS 14 or newer
- Xcode 26.3 or a Swift 6.2-compatible toolchain

Make sure the expected Xcode is selected:

```bash
xcode-select -p
swift --version
```

## Build And Run

From the repository root:

```bash
swift build --disable-sandbox
swift run --disable-sandbox Reposes
```

The helper script builds a local `.app` bundle named `Repozess.app`:

```bash
make run
```

## Tests

Run the root suite:

```bash
swift test --disable-sandbox
```

Run the full package matrix:

```bash
swift test --disable-sandbox
swift test --package-path Packages/ReposesCore
swift test --package-path Packages/ReposesIndexing
swift test --package-path Packages/ReposesGraph
swift test --package-path Packages/ReposesScene
swift test --package-path Packages/ReposesCanvasEngine
swift test --package-path Packages/ReposesShell
swift test --package-path Packages/RepoSessUI
```

Helper commands:

```bash
make test
make verify
make coverage
```

`--disable-sandbox` is required for the root package because the app target may need to invoke macOS signing tools while SwiftPM applies debug entitlements.

## Contributing

See [CONTRIBUTING.md](./CONTRIBUTING.md) for local workflow, architecture rules, and test expectations.

## Security

See [SECURITY.md](./SECURITY.md) for supported reporting channels.

## License

Repozess is available under the MIT License. See [LICENSE](./LICENSE).

## AI Disclaimer

This project was aided by agentic AI tools, primarily Codex.
