import Foundation
import Testing
import ReposesGeometry
import ReposesRepositoryModel
import ReposesRepositoryScanning
import ReposesSemanticGraphModel
import ReposesShellSupport
@testable import ReposesWorkspaceFeature

@Suite("Workspace State")
struct WorkspaceStateTests {
    private static let sharedWorkspaceFixtureURL: URL = {
        let rootURL = FileManager.default.temporaryDirectory
            .appending(path: "RepoSessTests-WorkspaceStateFixture", directoryHint: .isDirectory)

        try? FileManager.default.removeItem(at: rootURL)
        try? FileManager.default.createDirectory(at: rootURL, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(
            at: rootURL.appending(path: "Sources", directoryHint: .isDirectory),
            withIntermediateDirectories: true
        )
        try? FileManager.default.createDirectory(
            at: rootURL.appending(path: "Stores", directoryHint: .isDirectory),
            withIntermediateDirectories: true
        )

        FileManager.default.createFile(
            atPath: rootURL.appending(path: "README.md").path,
            contents: Data("# Demo".utf8)
        )

        FileManager.default.createFile(
            atPath: rootURL.appending(path: ".DS_Store").path,
            contents: Data()
        )

        try? FileManager.default.createDirectory(
            at: rootURL.appending(path: ".git", directoryHint: .isDirectory),
            withIntermediateDirectories: true
        )

        FileManager.default.createFile(
            atPath: rootURL.appending(path: "Sources/App.swift").path,
            contents: Data(
                """
                import SwiftUI

                @MainActor
                struct App: View {
                    @State private var query = ""
                    @State private var sessionStore = SessionStore()
                    var body: some View { Text(query) }
                    func openRepository() {
                        Task {
                            await sessionStore.load()
                        }
                    }
                }
                """.utf8
            )
        )

        FileManager.default.createFile(
            atPath: rootURL.appending(path: "Stores/SessionStore.swift").path,
            contents: Data(
                """
                @Observable
                final class SessionStore {
                    var repositories: [String] = []
                    func load() async {}
                }
                """.utf8
            )
        )

        return rootURL.standardizedFileURL
    }()

    @Test
    @MainActor
    func openFolderBuildsWorkspaceTreeAndSemanticGraph() async throws {
        let tempDirectory = try makeWorkspaceFixture()
        let state = WorkspaceState(userDefaults: makeUserDefaults())

        state.openFolder(tempDirectory)
        await waitForIndexingToFinish(state)

        #expect(state.loadErrorMessage == nil)
        #expect(state.workspaceRoot?.url == tempDirectory.standardizedFileURL)
        #expect(state.selectedItemURL == tempDirectory.standardizedFileURL)
        #expect(state.workspaceRoot?.children?.count == 3)
        #expect(state.semanticGraph.nodes.isEmpty == false)
        #expect(state.recentWorkspaces.first?.url == tempDirectory.standardizedFileURL)
        #expect(state.presentationMode == .directExpanded)
        #expect(state.graphLegendVisible == false)
        #expect(state.selectedSemanticNode == nil)
    }

    @Test
    @MainActor
    func openFileLoadsRepositoryRootAndSelectsSemanticNode() async throws {
        let tempDirectory = try makeWorkspaceFixture()
        let fileURL = tempDirectory.appending(path: "Sources/App.swift")
        let state = WorkspaceState(userDefaults: makeUserDefaults())

        state.openFile(fileURL)
        await waitForIndexingToFinish(state, requireSemanticSelection: true)

        #expect(state.loadErrorMessage == nil)
        #expect(state.workspaceRoot?.url == tempDirectory.standardizedFileURL)
        #expect(state.selectedItemURL == fileURL.standardizedFileURL)
        #expect(state.selectedNode?.displayName == "App.swift")
        #expect(state.selectedSemanticNode?.title == "App")
        #expect(state.expandedSemanticNodeIDs.isEmpty)
    }

    @Test
    @MainActor
    func selectingNonSemanticFileClearsFocusedSemanticNode() async throws {
        let tempDirectory = try makeWorkspaceFixture()
        let readmeURL = tempDirectory.appending(path: "README.md")
        let state = WorkspaceState(userDefaults: makeUserDefaults())

        state.openFolder(tempDirectory)
        await waitForIndexingToFinish(state)
        state.selectFileURL(readmeURL)

        #expect(state.selectedItemURL == readmeURL.standardizedFileURL)
        #expect(state.selectedSemanticNode == nil)
    }

    @Test
    @MainActor
    func selectingDirectoryScopesGraphToThatSubtree() async throws {
        let tempDirectory = try makeWorkspaceFixture()
        let storesURL = tempDirectory.appending(path: "Stores", directoryHint: .isDirectory)
        let state = WorkspaceState(userDefaults: makeUserDefaults())

        state.openFolder(tempDirectory)
        await waitForIndexingToFinish(state)

        let unscopedTitles = Set(state.semanticGraph.nodes.map(\.title))

        state.selectFileURL(storesURL)

        let scopedTitles = Set(state.semanticGraph.nodes.map(\.title))
        #expect(state.selectedItemURL == storesURL.standardizedFileURL)
        #expect(state.graphScopeURL == storesURL.standardizedFileURL)
        #expect(state.graphScopeLabel == "Stores")
        #expect(state.selectedSemanticNode?.title == "SessionStore")
        #expect(scopedTitles.isSubset(of: unscopedTitles))
        #expect(scopedTitles.contains("SessionStore"))
        #expect(scopedTitles.contains("App") == false)
    }

    @Test
    @MainActor
    func selectingSemanticNodeSyncsFileSelectionAndSecondSelectionClearsIt() async throws {
        let tempDirectory = try makeWorkspaceFixture()
        let state = WorkspaceState(userDefaults: makeUserDefaults())

        state.openFolder(tempDirectory)
        await waitForIndexingToFinish(state)

        let sessionStoreNode = try #require(state.semanticGraph.nodes.first(where: { $0.title == "SessionStore" }))
        let expectedFileURL = tempDirectory.appending(path: "Stores/SessionStore.swift").standardizedFileURL

        state.selectSemanticNode(id: sessionStoreNode.id)
        #expect(state.selectedSemanticNodeID == sessionStoreNode.id)
        #expect(state.selectedItemURL == expectedFileURL)
        #expect(state.graphScopeURL == nil)

        state.selectSemanticNode(id: sessionStoreNode.id)
        #expect(state.selectedSemanticNodeID == nil)
        #expect(state.selectedItemURL == expectedFileURL)
    }

    @Test
    @MainActor
    func zoomActionsClampAndResetCorrectly() {
        let state = WorkspaceState(userDefaults: makeUserDefaults())

        for _ in 0..<20 {
            state.zoomIn()
        }

        #expect(abs(state.zoomScale - WorkspaceState.maximumZoom) < 0.000_1)
        #expect(abs(state.viewport.zoomScale - WorkspaceState.maximumZoom) < 0.000_1)

        for _ in 0..<80 {
            state.zoomOut()
        }

        #expect(abs(state.zoomScale - WorkspaceState.minimumZoom) < 0.000_1)
        #expect(abs(state.viewport.zoomScale - WorkspaceState.minimumZoom) < 0.000_1)

        state.resetZoom()

        #expect(abs(state.zoomScale - 1.0) < 0.000_1)
        #expect(abs(state.viewport.zoomScale - 1.0) < 0.000_1)
    }

    @Test
    @MainActor
    func applyViewportUpdatesViewportAndSyncsZoomScale() {
        let state = WorkspaceState(userDefaults: makeUserDefaults())
        let viewport = CanvasViewport(
            zoomScale: 1.75,
            visibleRect: CGRect(x: 400, y: 600, width: 900, height: 700),
            logicalOrigin: CGPoint(x: -120, y: 48),
            documentSize: CGSize(width: 24_000, height: 24_000)
        )

        state.applyViewport(viewport)

        #expect(state.zoomScale == 1.75)
        #expect(state.viewport == viewport)
    }

    @Test
    @MainActor
    func openingWorkspaceAdvancesCameraFitToken() async throws {
        let tempDirectory = try makeWorkspaceFixture()
        let state = WorkspaceState(userDefaults: makeUserDefaults())
        let initialToken = state.cameraFitToken

        state.openFolder(tempDirectory)
        await waitForIndexingToFinish(state)

        #expect(state.cameraFitToken == initialToken + 1)
        #expect(state.viewport == .empty)
    }

    @Test
    @MainActor
    func openingWorkspaceUsesConfiguredInitialGraphZoom() async throws {
        let tempDirectory = try makeWorkspaceFixture()
        let defaults = makeUserDefaults()
        let preferences = ReposesPreferences(userDefaults: defaults)
        preferences.initialGraphZoom = 1.35
        let state = WorkspaceState(userDefaults: defaults, preferences: preferences)

        state.openFolder(tempDirectory)
        await waitForIndexingToFinish(state)

        #expect(state.zoomScale == 1.35)
        #expect(state.viewport.zoomScale == 1.35)
        #expect(state.cameraFitZoomOverride == 1.35)
    }

    @Test
    @MainActor
    func openingWorkspaceAppliesSidebarAndInspectorDefaults() async throws {
        let tempDirectory = try makeWorkspaceFixture()
        let defaults = makeUserDefaults()
        let preferences = ReposesPreferences(userDefaults: defaults)
        preferences.autoShowSidebarOnOpen = false
        preferences.autoShowInspectorOnOpen = false
        preferences.defaultGraphPresentationMode = .expanded
        preferences.showsGraphLegend = true
        let state = WorkspaceState(userDefaults: defaults, preferences: preferences)

        state.sidebarVisible = true
        state.inspectorVisible = true
        state.openFolder(tempDirectory)
        await waitForIndexingToFinish(state)

        #expect(state.sidebarVisible == false)
        #expect(state.inspectorVisible == false)
        #expect(state.presentationMode == .directExpanded)
        #expect(state.graphLegendVisible)
    }

    @Test
    @MainActor
    func edgeVisibilityControlsFilterSemanticGraphFamilies() async throws {
        let tempDirectory = try makeWorkspaceFixture()
        let state = WorkspaceState(userDefaults: makeUserDefaults())

        state.openFolder(tempDirectory)
        await waitForIndexingToFinish(state)

        let baselineEdgeKinds = Set(state.semanticGraph.edges.map(\.kind))
        #expect(baselineEdgeKinds.contains(.state))
        #expect(baselineEdgeKinds.contains(.async))

        state.toggleEdgeKindVisibility(.async)
        #expect(state.semanticGraph.edges.contains(where: { $0.kind == .async }) == false)
        #expect(state.semanticGraph.edges.contains(where: { $0.kind == .state }))

        state.hideAllEdgeKinds()
        #expect(state.semanticGraph.edges.isEmpty)

        state.setAllEdgeKindsVisible()
        #expect(Set(state.semanticGraph.edges.map(\.kind)) == baselineEdgeKinds)
    }

    @Test
    @MainActor
    func preferencesPersistThemeBackgroundConfiguration() {
        let defaults = makeUserDefaults()
        let preferences = ReposesPreferences(userDefaults: defaults)

        preferences.usesThemeBackgrounds = true
        preferences.backgroundTheme = .xcode
        preferences.xcodeThemeGridLineOpacity = 0.42
        preferences.xcodeThemeNodeOpacity = 0.67

        let reloaded = ReposesPreferences(userDefaults: defaults)

        #expect(reloaded.usesThemeBackgrounds)
        #expect(reloaded.backgroundTheme == .xcode)
        #expect(reloaded.xcodeThemeGridLineOpacity == 0.42)
        #expect(reloaded.xcodeThemeNodeOpacity == 0.67)
        #expect(reloaded.activeThemeConfiguration == AppThemeConfiguration(
            theme: .xcode,
            xcodeGridLineOpacity: 0.42,
            xcodeNodeOpacity: 0.67
        ))

        reloaded.usesThemeBackgrounds = false
        #expect(reloaded.activeThemeConfiguration == nil)
    }

    @Test
    @MainActor
    func resetGraphFocusClearsSemanticSelection() async throws {
        let tempDirectory = try makeWorkspaceFixture()
        let fileURL = tempDirectory.appending(path: "Sources/App.swift")
        let state = WorkspaceState(userDefaults: makeUserDefaults())

        state.openFile(fileURL)
        await waitForIndexingToFinish(state, requireSemanticSelection: true)
        #expect(state.selectedSemanticNode?.title == "App")

        state.resetGraphFocus()

        #expect(state.selectedSemanticNode == nil)
        #expect(state.expandedSemanticNodeIDs.isEmpty)
        #expect(state.selectedItemURL == tempDirectory.standardizedFileURL)
    }

    @Test
    @MainActor
    func clearSemanticHighlightOnlyClearsDirectExpandedSelection() async throws {
        let tempDirectory = try makeWorkspaceFixture()
        let fileURL = tempDirectory.appending(path: "Sources/App.swift")
        let state = WorkspaceState(userDefaults: makeUserDefaults())

        state.openFile(fileURL)
        await waitForIndexingToFinish(state, requireSemanticSelection: true)
        let selectedID = state.selectedSemanticNodeID

        state.presentationMode = .directExpanded
        state.clearSemanticHighlight()
        #expect(state.selectedSemanticNodeID == nil)

        state.selectSemanticNode(id: selectedID!)
        state.presentationMode = .simple
        let selectedIDAfterModeSwitch = state.selectedSemanticNodeID
        state.clearSemanticHighlight()
        #expect(state.selectedSemanticNodeID == selectedIDAfterModeSwitch)
    }

    @Test
    @MainActor
    func graphProjectionUsesSelectedSemanticNodeForCardEmphasis() async throws {
        let tempDirectory = try makeWorkspaceFixture()
        let fileURL = tempDirectory.appending(path: "Sources/App.swift")
        let state = WorkspaceState(userDefaults: makeUserDefaults())

        state.openFile(fileURL)
        await waitForIndexingToFinish(state, requireSemanticSelection: true)
        state.presentationMode = .directExpanded

        let selectedID = try #require(state.selectedSemanticNodeID)
        let projection = state.graphProjection
        let selectedPlacement = try #require(projection.nodes.first(where: { $0.id == selectedID }))
        let nonSelectedPlacements = projection.nodes.filter { $0.id != selectedID }

        #expect(projection.focusID == nil)
        #expect(selectedPlacement.emphasis == .focus)
        #expect(nonSelectedPlacements.allSatisfy { $0.emphasis == .focus })
    }

    @Test
    @MainActor
    func overviewCanOverlaySpecializedLensRelationshipsWithoutChangingCards() async throws {
        let tempDirectory = try makeWorkspaceFixture()
        let state = WorkspaceState(userDefaults: makeUserDefaults())

        state.openFolder(tempDirectory)
        await waitForIndexingToFinish(state)

        state.activeLens = .overview
        let baseTitles = Set(state.semanticGraph.nodes.map(\.title))
        let baseEdgeKinds = Set(state.semanticGraph.edges.map(\.kind))

        state.toggleOverviewOverlay(.swiftUI)
        state.toggleOverviewOverlay(.concurrency)

        let overlaidTitles = Set(state.semanticGraph.nodes.map(\.title))
        let overlaidEdgeKinds = Set(state.semanticGraph.edges.map(\.kind))

        #expect(baseTitles == overlaidTitles)
        #expect(baseEdgeKinds.isSubset(of: overlaidEdgeKinds))
        #expect(baseEdgeKinds.contains(.state))
        #expect(baseEdgeKinds.contains(.async))
        #expect(overlaidEdgeKinds.contains(.state))
        #expect(overlaidEdgeKinds.contains(.async))
    }

    @Test
    @MainActor
    func preferencesFallbackToGuidedModeWhenStoredValueIsInvalid() {
        let defaults = makeUserDefaults()
        defaults.set("bogus", forKey: "Repozess.defaultGraphPresentationMode")

        let preferences = ReposesPreferences(userDefaults: defaults)

        #expect(preferences.defaultGraphPresentationMode == .directExpanded)
        #expect(defaults.string(forKey: "Repozess.defaultGraphPresentationMode") == "bogus")
    }

    @Test
    @MainActor
    func preferencesClampInitialGraphZoomToSupportedRange() {
        let defaults = makeUserDefaults()
        let preferences = ReposesPreferences(userDefaults: defaults)

        preferences.initialGraphZoom = 10
        #expect(preferences.initialGraphZoom == 2.5)

        preferences.initialGraphZoom = 0.1
        #expect(preferences.initialGraphZoom == 0.4)
    }

    @Test
    @MainActor
    func preferencesClampMindMapSpreadScaleToSupportedRange() {
        let defaults = makeUserDefaults()
        let preferences = ReposesPreferences(userDefaults: defaults)

        preferences.mindMapSpreadScale = 10
        #expect(preferences.mindMapSpreadScale == 10)

        preferences.mindMapSpreadScale = 0.1
        #expect(preferences.mindMapSpreadScale == 0.8)

        preferences.mindMapSpreadScale = 20
        #expect(preferences.mindMapSpreadScale == 12.0)
    }

    @Test
    @MainActor
    func preferencesPersistDefaultGraphLayoutStyleAndWorkspaceUsesIt() {
        let defaults = makeUserDefaults()
        let preferences = ReposesPreferences(userDefaults: defaults)

        preferences.defaultGraphLayoutStyle = .mindMap
        let state = WorkspaceState(userDefaults: defaults, preferences: preferences)

        #expect(state.graphLayoutStyle == .mindMap)

        state.graphLayoutStyle = .topDown
        #expect(preferences.defaultGraphLayoutStyle == .topDown)
    }

    @Test
    @MainActor
    func floorsSeedDefaultPresets() {
        let state = WorkspaceState(userDefaults: makeUserDefaults())

        #expect(state.sortedFloors.map(\.name) == ["Ground", "State Flow", "Protocols", "Concurrency"])
        #expect(state.activeFloor?.name == "Ground")
        #expect(state.activeLens == .overview)
    }

    @Test
    @MainActor
    func floorsCreateAndActivate() {
        let state = WorkspaceState(userDefaults: makeUserDefaults())
        let groundID = state.activeFloorID
        let initialFloorCount = state.floors.count

        let floor2ID = state.createFloor(named: "Floor 2")

        #expect(state.floors.count == initialFloorCount + 1)
        #expect(state.activeFloorID == groundID)
        #expect(state.activeFloor?.name == "Ground")

        state.activateFloor(id: groundID)
        #expect(state.activeFloorID == groundID)

        state.activateFloor(id: floor2ID)
        #expect(state.activeFloorID == floor2ID)
        #expect(state.activeFloor?.name == "Floor 2")
    }

    @Test
    @MainActor
    func floorActivationRestoresViewportSnapshot() {
        let state = WorkspaceState(userDefaults: makeUserDefaults())
        let groundID = state.activeFloorID
        let groundViewport = CanvasViewport(
            zoomScale: 1.4,
            visibleRect: CGRect(x: 250, y: 320, width: 780, height: 560),
            logicalOrigin: CGPoint(x: 90, y: 45),
            documentSize: CGSize(width: 10_000, height: 10_000)
        )
        state.applyViewport(groundViewport)

        let floor2ID = state.createFloor(named: "Floor 2")
        let floor2Viewport = CanvasViewport(
            zoomScale: 0.72,
            visibleRect: CGRect(x: 860, y: 920, width: 780, height: 560),
            logicalOrigin: CGPoint(x: -130, y: 260),
            documentSize: CGSize(width: 10_000, height: 10_000)
        )
        state.activateFloor(id: floor2ID)
        state.applyViewport(floor2Viewport)

        state.activateFloor(id: groundID)
        #expect(state.activeFloorID == groundID)
        #expect(state.viewport.isApproximatelyEqual(to: groundViewport, tolerance: 0.001))

        state.activateFloor(id: floor2ID)
        #expect(state.activeFloorID == floor2ID)
        #expect(state.viewport.isApproximatelyEqual(to: floor2Viewport, tolerance: 0.001))
    }

    @Test
    @MainActor
    func floorActivationCanSkipCapturingPreviewState() {
        let state = WorkspaceState(userDefaults: makeUserDefaults())
        let groundID = state.activeFloorID

        let floor2ID = state.createFloor(named: "Floor 2")
        let floor2Viewport = CanvasViewport(
            zoomScale: 0.92,
            visibleRect: CGRect(x: 420, y: 510, width: 760, height: 540),
            logicalOrigin: CGPoint(x: -80, y: 140),
            documentSize: CGSize(width: 10_000, height: 10_000)
        )
        state.activateFloor(id: floor2ID)
        state.applyViewport(floor2Viewport)

        state.viewport = CanvasViewport(
            zoomScale: 1.8,
            visibleRect: CGRect(x: 1_200, y: 1_600, width: 760, height: 540),
            logicalOrigin: CGPoint(x: 320, y: 460),
            documentSize: CGSize(width: 10_000, height: 10_000)
        )
        state.zoomScale = 1.8

        state.activateFloor(
            id: groundID,
            restoreSnapshot: false,
            captureSnapshot: false
        )
        state.activateFloor(id: floor2ID)

        #expect(state.viewport.isApproximatelyEqual(to: floor2Viewport, tolerance: 0.001))
        #expect(abs(state.zoomScale - floor2Viewport.zoomScale) < 0.000_1)
    }

    @Test
    @MainActor
    func deletingInactiveFloorCompactsOrdering() {
        let state = WorkspaceState(userDefaults: makeUserDefaults())
        let floor2ID = state.createFloor(named: "Floor 2")
        _ = state.createFloor(named: "Floor 3")

        #expect(state.deleteFloor(id: floor2ID))
        #expect(state.sortedFloors.contains(where: { $0.name == "Floor 2" }) == false)
        #expect(state.sortedFloors.map(\.order) == Array(0..<state.sortedFloors.count))
        #expect(state.activeFloor?.name == "Ground")
        #expect(state.viewportSnapshot(forFloorID: floor2ID) == nil)
    }

    @Test
    @MainActor
    func deletingActiveFloorSelectsNearestReplacement() {
        let state = WorkspaceState(userDefaults: makeUserDefaults())
        _ = state.createFloor(named: "Floor 2")
        let floor3ID = state.createFloor(named: "Floor 3")

        #expect(state.activateFloor(id: floor3ID))
        #expect(state.deleteFloor(id: floor3ID))
        #expect(state.activeFloor?.name == "Floor 2")
    }

    @Test
    @MainActor
    func deletingLastRemainingFloorIsRejected() {
        let state = WorkspaceState(userDefaults: makeUserDefaults())

        while state.sortedFloors.count > 1 {
            let candidateID = try! #require(state.sortedFloors.last?.id)
            #expect(state.deleteFloor(id: candidateID))
        }

        #expect(state.deleteFloor(id: state.activeFloorID) == false)
        #expect(state.sortedFloors.count == 1)
    }

    @Test
    @MainActor
    func specializedFloorsKeepOverviewNodesWhileFilteringEdgeFamilies() async throws {
        let tempDirectory = try makeWorkspaceFixture()
        let state = WorkspaceState(userDefaults: makeUserDefaults())

        state.openFolder(tempDirectory)
        await waitForIndexingToFinish(state)

        let groundFloorID = try #require(state.sortedFloors.first(where: { $0.name == "Ground" })?.id)
        let stateFlowFloorID = try #require(state.sortedFloors.first(where: { $0.name == "State Flow" })?.id)

        state.activateFloor(id: groundFloorID, restoreSnapshot: false, captureSnapshot: false)
        let groundTitles = Set(state.semanticGraph.nodes.map(\.title))
        let groundEdgeKinds = Set(state.semanticGraph.edges.map(\.kind))

        state.activateFloor(id: stateFlowFloorID, restoreSnapshot: false, captureSnapshot: false)
        let stateFlowTitles = Set(state.semanticGraph.nodes.map(\.title))
        let stateFlowEdgeKinds = Set(state.semanticGraph.edges.map(\.kind))

        #expect(state.activeLens == .swiftUI)
        #expect(groundTitles == stateFlowTitles)
        #expect(groundEdgeKinds.contains(.async))
        #expect(stateFlowEdgeKinds.contains(.async) == false)
        #expect(stateFlowEdgeKinds.isSubset(of: [.contains, .declares, .hasMember, .structural, .state, .binding]))
        #expect(stateFlowEdgeKinds.contains(.state) || stateFlowEdgeKinds.contains(.binding))
    }

    @Test
    @MainActor
    func closeWorkspaceClearsSemanticSessionStateAndStaleFilters() async throws {
        let tempDirectory = try makeWorkspaceFixture()
        let storesURL = tempDirectory.appending(path: "Stores", directoryHint: .isDirectory)
        let state = WorkspaceState(userDefaults: makeUserDefaults())

        state.openFolder(tempDirectory)
        await waitForIndexingToFinish(state)

        let assistantNodeID = try #require(state.semanticGraph.nodes.first(where: { $0.title == "SessionStore" })?.id)
        state.selectFileURL(storesURL)
        state.addAssistantContextNode(id: assistantNodeID)
        state.toggleAssistantContextCaptureMode()
        state.toggleEdgeKindVisibility(.async)
        state.setFloorOverviewVisible(true)
        _ = state.createFloor(named: "Investigation")

        state.closeWorkspace()

        #expect(state.workspaceRoot == nil)
        #expect(state.selectedItemURL == nil)
        #expect(state.graphScopeURL == nil)
        #expect(state.loadErrorMessage == nil)
        #expect(state.repositoryIndex.entities.isEmpty)
        #expect(state.semanticGraph.nodes.isEmpty)
        #expect(state.assistantContextNodeIDs.isEmpty)
        #expect(state.assistantContextCaptureMode == false)
        #expect(state.hiddenEdgeKinds.isEmpty)
        #expect(state.floorOverviewVisible == false)
        #expect(state.sortedFloors.map(\.name) == ["Ground", "State Flow", "Protocols", "Concurrency"])
        #expect(state.activeFloor?.name == "Ground")
        #expect(state.activeLens == .overview)
    }

    @Test
    @MainActor
    func openingMissingWorkspaceSurfacesErrorWithoutAddingRecentEntry() async throws {
        let state = WorkspaceState(userDefaults: makeUserDefaults())
        let missingURL = FileManager.default.temporaryDirectory
            .appending(path: "RepoSessTests-Missing-\(UUID().uuidString)", directoryHint: .isDirectory)

        state.openFolder(missingURL)
        await waitForIndexingToFinish(state)

        #expect(state.workspaceRoot == nil)
        #expect(state.selectedItemURL == nil)
        #expect(state.semanticGraph.nodes.isEmpty)
        #expect(state.recentWorkspaces.isEmpty)
        #expect(state.loadErrorMessage?.isEmpty == false)
    }

    @Test
    @MainActor
    func openRecentWorkspaceMovesExistingEntryToFrontWithoutDuplication() async throws {
        let defaults = makeUserDefaults()
        let state = WorkspaceState(userDefaults: defaults)
        let firstWorkspace = try makeWorkspaceFixture()
        let secondWorkspace = try makeWorkspaceFixture(named: "AltWorkspace") { content in
            content + "\nfunc alternate() {}"
        }

        state.openFolder(firstWorkspace)
        await waitForIndexingToFinish(state)
        state.openFolder(secondWorkspace)
        await waitForIndexingToFinish(state)

        let firstRecent = try #require(state.recentWorkspaces.first(where: { $0.url == firstWorkspace.standardizedFileURL }))
        state.openRecentWorkspace(firstRecent)
        await waitForIndexingToFinish(state)

        #expect(state.recentWorkspaces.first?.url == firstWorkspace.standardizedFileURL)
        #expect(Set(state.recentWorkspaces.map(\.url)).count == state.recentWorkspaces.count)
    }

    @Test
    @MainActor
    func assistantContextOnlyAcceptsSemanticNodesAndDeduplicates() async throws {
        let tempDirectory = try makeWorkspaceFixture()
        let state = WorkspaceState(userDefaults: makeUserDefaults())

        state.openFolder(tempDirectory)
        await waitForIndexingToFinish(state)

        let validID = try #require(state.semanticGraph.nodes.first(where: { $0.title == "App" })?.id)
        state.addAssistantContextNode(id: validID)
        state.addAssistantContextNode(id: validID)
        state.addAssistantContextNode(id: "missing-node")

        #expect(state.assistantContextNodeIDs == [validID])

        state.removeAssistantContextNode(id: validID)
        #expect(state.assistantContextNodeIDs.isEmpty)
    }

    @Test
    @MainActor
    func dogfoodGraphModeAccumulatesClickedExpansions() async throws {
        let tempDirectory = try makeWorkspaceFixture()
        let preferences = ReposesPreferences(userDefaults: makeUserDefaults())
        preferences.usesDogfoodGraphMode = true
        let state = WorkspaceState(userDefaults: makeUserDefaults(), preferences: preferences)

        state.openFolder(tempDirectory)
        await waitForIndexingToFinish(state)

        #expect(state.displayedPresentationMode == .dogfood)
        #expect(state.graphProjection.nodes.count == 1)

        let firstID = try #require(state.graphProjection.nodes.first?.id)
        state.selectSemanticNode(id: firstID)
        #expect(state.expandedSemanticNodeIDs.contains(firstID))
        #expect(state.graphProjection.nodes.count > 1)

        let childID = try #require(state.graphProjection.nodes.map(\.id).first { $0 != firstID })
        state.selectSemanticNode(id: childID)
        #expect(state.expandedSemanticNodeIDs.contains(firstID))
        #expect(state.expandedSemanticNodeIDs.contains(childID))
    }

    @Test
    @MainActor
    func searchTextDebouncesIntoSearchQueryAndClearsWhenEmptied() async throws {
        let tempDirectory = try makeWorkspaceFixture()
        let state = WorkspaceState(userDefaults: makeUserDefaults())

        state.openFolder(tempDirectory)
        await waitForIndexingToFinish(state)

        state.searchText = "session"
        await waitForCondition(timeoutNanoseconds: 1_000_000_000) {
            state.searchQuery == "session"
        }
        #expect(state.searchQuery == "session")

        state.searchText = "   "
        await waitForCondition(timeoutNanoseconds: 500_000_000) {
            state.searchQuery.isEmpty
        }
        #expect(state.searchQuery.isEmpty)
    }

    @Test
    @MainActor
    func reopeningCurrentWorkspacePreservesSelectionAndExpandedNodes() async throws {
        let tempDirectory = try makeWorkspaceFixture()
        let state = WorkspaceState(userDefaults: makeUserDefaults())

        state.openFolder(tempDirectory)
        await waitForIndexingToFinish(state)

        let selectedID = try #require(state.semanticGraph.nodes.first(where: { $0.title == "SessionStore" })?.id)
        state.selectSemanticNode(id: selectedID)
        state.expandedSemanticNodeIDs = [selectedID]

        state.openFolder(tempDirectory)
        await waitForIndexingToFinish(state)

        #expect(state.workspaceRoot?.url == tempDirectory.standardizedFileURL)
        #expect(state.selectedSemanticNodeID == selectedID)
        #expect(state.expandedSemanticNodeIDs == [selectedID])
    }

    @Test
    @MainActor
    func reopeningWorkspaceUsesSavedIndexWithoutTriggeringFreshReindex() async throws {
        let tempDirectory = try makeWorkspaceFixture(named: "CachedWorkspace")
        let defaults = makeUserDefaults()

        let warmState = WorkspaceState(userDefaults: defaults)
        warmState.openFolder(tempDirectory)
        await waitForIndexingToFinish(warmState)

        let state = WorkspaceState(userDefaults: makeUserDefaults())
        state.openFolder(tempDirectory)

        await waitForCondition(timeoutNanoseconds: 1_000_000_000) {
            state.workspaceRoot?.url == tempDirectory.standardizedFileURL &&
                state.repositoryIndex.entities.isEmpty == false &&
                state.diagnostics.load.cachedApplyMilliseconds != nil
        }

        #expect(state.isIndexingWorkspace == false)
        #expect(state.repositoryIndex.entities.isEmpty == false)
        #expect(state.diagnostics.load.cacheStatus == .hit)
        #expect(state.diagnostics.load.cachedApplyMilliseconds != nil)
    }

    @Test
    @MainActor
    func laterOpenRequestWinsOverEarlierWorkspaceLoad() async throws {
        let firstWorkspace = try makeWorkspaceFixture(named: "FirstWorkspace")
        let secondWorkspace = try makeWorkspaceFixture(named: "SecondWorkspace") { content in
            content + "\nstruct SecondaryFeature {}"
        }
        let state = WorkspaceState(userDefaults: makeUserDefaults())

        state.openFolder(firstWorkspace)
        state.openFolder(secondWorkspace)
        await waitForIndexingToFinish(state)

        #expect(state.workspaceRoot?.url == secondWorkspace.standardizedFileURL)
        #expect(state.selectedItemURL == secondWorkspace.standardizedFileURL)
        #expect(state.loadErrorMessage == nil)
    }

    @Test
    @MainActor
    func switchActiveFloorInDisplayOrderFollowsVisibleStackOrdering() {
        let state = WorkspaceState(userDefaults: makeUserDefaults())

        #expect(state.switchActiveFloorInDisplayOrder(by: -1))
        #expect(state.activeFloor?.name == "State Flow")

        #expect(state.switchActiveFloorInDisplayOrder(by: 1))
        #expect(state.activeFloor?.name == "Ground")

        #expect(state.switchActiveFloorInDisplayOrder(by: 99) == false)
    }

    @Test
    @MainActor
    func overviewOverlayTogglesIgnoreUnsupportedLensesAndNonOverviewFloors() {
        let state = WorkspaceState(userDefaults: makeUserDefaults())
        let initialOverlays = state.overviewOverlayLenses
        let stateFlowFloorID = try! #require(state.sortedFloors.first(where: { $0.name == "State Flow" })?.id)

        state.toggleOverviewOverlay(.dependencies)
        #expect(state.overviewOverlayLenses == initialOverlays)

        state.activateFloor(id: stateFlowFloorID, restoreSnapshot: false, captureSnapshot: false)
        let nonOverviewOverlays = state.overviewOverlayLenses
        state.toggleOverviewOverlay(.concurrency)
        #expect(state.overviewOverlayLenses == nonOverviewOverlays)
    }

    @Test
    func fileTreeLoaderSortsDirectoriesBeforeFilesAndSkipsHiddenEntries() throws {
        let tempDirectory = try makeWorkspaceFixture()
        let root = try FileTreeLoader().loadTree(at: tempDirectory)
        let childNames = root.children?.map(\.displayName) ?? []

        #expect(childNames == ["Sources", "Stores", "README.md"])
        #expect(root.children?.contains(where: { $0.displayName == ".git" }) == false)
        #expect(root.children?.contains(where: { $0.displayName == ".DS_Store" }) == false)
    }

    private func makeWorkspaceFixture() throws -> URL {
        Self.sharedWorkspaceFixtureURL
    }

    private func makeWorkspaceFixture(
        named name: String,
        appMutator: (String) -> String = { $0 }
    ) throws -> URL {
        let rootURL = FileManager.default.temporaryDirectory
            .appending(path: "RepoSessTests-\(name)-\(UUID().uuidString)", directoryHint: .isDirectory)

        try FileManager.default.createDirectory(at: rootURL, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(
            at: rootURL.appending(path: "Sources", directoryHint: .isDirectory),
            withIntermediateDirectories: true
        )
        try FileManager.default.createDirectory(
            at: rootURL.appending(path: "Stores", directoryHint: .isDirectory),
            withIntermediateDirectories: true
        )
        try FileManager.default.createDirectory(
            at: rootURL.appending(path: ".git", directoryHint: .isDirectory),
            withIntermediateDirectories: true
        )

        FileManager.default.createFile(
            atPath: rootURL.appending(path: "README.md").path,
            contents: Data("# \(name)".utf8)
        )

        FileManager.default.createFile(
            atPath: rootURL.appending(path: "Sources/App.swift").path,
            contents: Data(appMutator(
                """
                import SwiftUI

                @MainActor
                struct App: View {
                    @State private var query = ""
                    @State private var sessionStore = SessionStore()
                    var body: some View { Text(query) }
                    func openRepository() {
                        Task {
                            await sessionStore.load()
                        }
                    }
                }
                """
            ).utf8)
        )

        FileManager.default.createFile(
            atPath: rootURL.appending(path: "Stores/SessionStore.swift").path,
            contents: Data(
                """
                @Observable
                final class SessionStore {
                    var repositories: [String] = []
                    func load() async {}
                }
                """.utf8
            )
        )

        return rootURL.standardizedFileURL
    }

    @MainActor
    private func waitForIndexingToFinish(
        _ state: WorkspaceState,
        requireSemanticSelection: Bool = false,
        timeoutNanoseconds: UInt64 = 4_000_000_000
    ) async {
        let start = DispatchTime.now().uptimeNanoseconds
        while state.isIndexingWorkspace {
            let now = DispatchTime.now().uptimeNanoseconds
            if now - start > timeoutNanoseconds {
                Issue.record("Timed out waiting for workspace indexing to complete")
                return
            }

            try? await Task.sleep(nanoseconds: 20_000_000)
        }

        guard requireSemanticSelection else {
            return
        }

        while state.selectedSemanticNodeID == nil {
            let now = DispatchTime.now().uptimeNanoseconds
            if now - start > timeoutNanoseconds {
                Issue.record("Timed out waiting for semantic selection after indexing")
                return
            }

            try? await Task.sleep(nanoseconds: 20_000_000)
        }
    }

    private func makeUserDefaults() -> UserDefaults {
        let suiteName = "RepoSessTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }

    @MainActor
    private func waitForCondition(
        timeoutNanoseconds: UInt64 = 1_000_000_000,
        condition: @escaping @MainActor () -> Bool
    ) async {
        let start = DispatchTime.now().uptimeNanoseconds
        while condition() == false {
            let now = DispatchTime.now().uptimeNanoseconds
            if now - start > timeoutNanoseconds {
                Issue.record("Timed out waiting for condition")
                return
            }

            try? await Task.sleep(nanoseconds: 20_000_000)
        }
    }
}
