<p align="center">
  <img src="repozess.icon/Assets/Image.png" alt="Repozess app icon" width="128">
</p>

# Repozess

Open an unfamiliar Swift project and see how its packages, files and types fit together. Repozess builds an interactive map on your Mac using SwiftSyntax.

[![A Swift repository mapped in Repozess](./screenshots/map.png)](./screenshots/map.png)

## Try a code walkthrough

1. Open a local Swift repository and pick a package in the [sidebar](./screenshots/sidebar.png).
2. Focus on a type and follow a [relationship](./screenshots/bindings.png) to another part of the codebase.
3. Check the [source snippet in the inspector](./screenshots/inspector.png) before drawing conclusions from the graph. Export the view to share it in a code review.

## What You Can Do

- Index local Swift repositories with SwiftSyntax.
- Explore overview and focused graph projections.
- Inspect symbols, files, relationships, and source snippets.
- Pan, zoom, select, and export graph views from a native canvas.
- Use the app entirely from source while binary distribution is still being prepared.

## Screenshots

| Sidebar navigation | Inspector context |
| --- | --- |
| ![Repozess sidebar navigation](./screenshots/sidebar.png) | ![Repozess inspector context](./screenshots/inspector.png) |

| Relationship bindings | Floor presets |
| --- | --- |
| ![Repozess relationship bindings](./screenshots/bindings.png) | ![Repozess floor presets](./screenshots/floors.png) |

## Project Status

Repozess is in alpha. It is usable for local Swift repository exploration, and its graph model and presentation rules are still evolving.

Currently supported:

- Swift source indexing
- Local repository analysis
- Semantic graph slicing
- Interactive SwiftUI/AppKit canvas rendering
- Package-level and integration test coverage

## Requirements

- macOS 14 or newer
- Xcode 26.3 or a Swift 6.2-compatible toolchain

Check your selected toolchain:

```bash
xcode-select -p
swift --version
```

## Build And Run

Clone the repository, then build and launch the app from the repository root:

```bash
swift build
swift run Reposes
```

You can also use the project helper, which builds and launches a local `Repozess.app` bundle:

```bash
make run
```

The root package uses `--disable-sandbox` because the app target may invoke macOS signing tools while SwiftPM applies debug entitlements.

## Tests

Run the main test suite:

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
make run
make test
make verify
make coverage
```

## Architecture

The public app name is **Repozess**. Most Swift packages and modules use the shorter `Reposes` prefix.

The repository is split into small packages so indexing, graph modeling, scene preparation, rendering, and shell UI can evolve independently:

```text
ReposesCore
  -> ReposesIndexing
  -> ReposesGraph
  -> ReposesScene
  -> ReposesCanvasEngine
  -> ReposesShell
  -> Reposes
```

`RepoSessUI` contains reusable semantic presentation components used by presentation-facing layers.

### Packages

- `Packages/ReposesCore`: shared value types and cross-package primitives
- `Packages/ReposesIndexing`: repository scope resolution, file loading, SwiftSyntax indexing, and index persistence
- `Packages/ReposesGraph`: semantic slicing, graph projection, and diagnostics
- `Packages/ReposesScene`: immutable scene snapshots prepared for rendering
- `Packages/ReposesCanvasEngine`: viewport math, gestures, caching, rendering coordination, and canvas interaction
- `Packages/ReposesShell`: SwiftUI shell, workspace coordination, settings, inspector flow, and exports
- `Packages/RepoSessUI`: reusable semantic presentation components

### Repository Layout

- `Sources/App`: thin app entry point
- `Sources/Launcher`: app bundle launcher target
- `Scripts/reposes`: local build, run, verify, and cleanup helper
- `Tests/ReposesTests`: root integration coverage across the extracted stack
- `audit`: package-level implementation audits

## Contributing

Contributions are welcome. Start with [CONTRIBUTING.md](./CONTRIBUTING.md) for local workflow, architecture rules, and test expectations.

Please use [SECURITY.md](./SECURITY.md) for vulnerability reports and [CODE_OF_CONDUCT.md](./CODE_OF_CONDUCT.md) for project conduct expectations.

## License

Repozess is available under the MIT License. See [LICENSE](./LICENSE).

## AI Disclosure

This project has been developed with help from agentic AI tools, primarily Codex.
