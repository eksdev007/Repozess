# Reposes

## Gist

The root package is deliberately thin. `Sources/App/ReposesApp.swift` starts `ReposesShellEntry`, while `Sources/Launcher/main.swift` builds and launches the `.app` bundle. Most behavior lives in the child packages, and the root-level test target acts as the integration harness for shell state and end-to-end graph projection.

## Correctness

- Package boundaries are clean: the root manifest mostly wires products together instead of duplicating logic.
- The launcher has explicit failure cases for build, missing bundle binary, and `execv` failure, which makes local runs debuggable.
- Integration coverage is strong at the root level: `WorkspaceStateTests` and `SemanticGraphProjectionTests` exercise workspace loading, selection, presentation modes, and layout behavior across packages.

## Pitfalls

- The root package is coupled to local repo layout. `Sources/Launcher/main.swift` hard-codes `Scripts/reposes` and `.build/<config>/Repozess.app`, so packaging changes will break the launcher before compile time catches it.
- `main.swift` mixes build orchestration and process replacement in one file. It is operational code rather than a launch shim.
- Root tests are valuable but concentrated around happy-path local fixtures; they do not validate launcher behavior or packaging drift.

## Optimization Opportunities

- Extract launcher path resolution and process spawning into a tiny support type so the CLI path can be tested without invoking `execv`.
- Add one focused test around launcher path derivation or script invocation contract if the launcher remains part of the developer workflow.

## Abstractions

- The root manifest is appropriately minimal and mostly acts as composition glue.
- The integration-test role is well chosen: package internals stay modular, while the root target verifies cross-package behavior.

## Features Covered

- macOS app entry via `ReposesShellEntry`
- local app bundling and launch workflow via `swift run app [debug|release]`
- cross-package workspace-state and graph-projection integration tests
