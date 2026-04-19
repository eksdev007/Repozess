import Foundation
import Testing
import ReposesRepositoryModel
import ReposesRepositoryScanning
import ReposesSemanticGraphModel
import ReposesWorkspaceGraph
import ReposesScene

@Suite("Semantic Graph Projection")
struct SemanticGraphProjectionTests {
    @Test
    func projectionIncludesIndexedAnimalModelsFromScopedFixture() throws {
        let rootURL = try makeAnimalWorkspace()
        let root = try FileTreeLoader().loadTree(at: rootURL)
        let graph = try WorkspaceGraphBuilder().build(from: root)

        let projection = graph.projection(
            lens: .overview,
            focusID: graph.defaultFocusID,
            presentationMode: .expanded
        )

        let titles = Set(projection.nodes.map { $0.node.title })
        #expect(titles.contains("Bird"))
        #expect(titles.contains("Cat"))
        #expect(titles.contains("Dog"))
    }

    @Test
    func guidedProjectionShowsBranchEdgesOnlyForExpandedNode() {
        let root = URL(fileURLWithPath: "/tmp/reposes-tests", isDirectory: true)
        let focus = makeNode(id: "focus", title: "WorkspaceState", kind: .store, root: root)
        let strong = makeNode(id: "strong", title: "SemanticGraphView", kind: .view, root: root)
        let medium = makeNode(id: "medium", title: "WorkspaceInspectorView", kind: .view, root: root)
        let connector = makeNode(id: "connector", title: "WorkspaceGraphBuilder", kind: .service, root: root)
        let weak = makeNode(id: "weak", title: "RecentWorkspace", kind: .model, root: root)
        let distant = makeNode(id: "distant", title: "WelcomeShellView", kind: .view, root: root)

        let graph = SemanticGraph(
            nodes: [focus, strong, medium, connector, weak, distant],
            edges: [
                .init(sourceID: focus.id, targetID: strong.id, kind: .state, label: "State", weight: 0.95),
                .init(sourceID: focus.id, targetID: medium.id, kind: .binding, label: "Binding", weight: 0.78),
                .init(sourceID: medium.id, targetID: connector.id, kind: .structural, label: nil, weight: 0.74),
                .init(sourceID: connector.id, targetID: strong.id, kind: .structural, label: nil, weight: 0.69),
                .init(sourceID: focus.id, targetID: weak.id, kind: .structural, label: nil, weight: 0.31),
                .init(sourceID: distant.id, targetID: weak.id, kind: .structural, label: nil, weight: 0.88)
            ],
            defaultFocusID: focus.id
        )

        let projection = graph.projection(
            lens: .overview,
            selectedNodeID: focus.id,
            expandedNodeIDs: [focus.id],
            presentationMode: .guided
        )

        let visibleIDs = Set(projection.nodes.map { $0.id })
        #expect(visibleIDs.contains(focus.id))
        #expect(visibleIDs.contains(strong.id))
        #expect(visibleIDs.contains(medium.id))
        #expect(visibleIDs.contains(weak.id))
        #expect(projection.nodes.first?.id == focus.id)
        #expect(projection.edges.allSatisfy { $0.edge.sourceID == focus.id || $0.edge.targetID == focus.id })
        #expect(Set(projection.edges.map(\.edge.id)).contains("focus->weak:structural") == false)
        #expect(projection.edges.count <= 14)
    }

    @Test
    func guidedProjectionWithoutFocusStartsFromTopLevelComponents() {
        let root = URL(fileURLWithPath: "/tmp/reposes-tests", isDirectory: true)
        let app = makeNode(id: "app", title: "ReposesApp", kind: .app, root: root)
        let store = makeNode(id: "store", title: "WorkspaceState", kind: .store, root: root)
        let view = makeNode(id: "view", title: "WorkspaceShellView", kind: .view, root: root)
        let model = makeNode(id: "model", title: "RecentWorkspace", kind: .model, root: root)

        let graph = SemanticGraph(
            nodes: [app, store, view, model],
            edges: [
                .init(sourceID: app.id, targetID: store.id, kind: .state, label: nil, weight: 0.92),
                .init(sourceID: store.id, targetID: view.id, kind: .binding, label: nil, weight: 0.81),
                .init(sourceID: store.id, targetID: model.id, kind: .structural, label: nil, weight: 0.46)
            ],
            defaultFocusID: app.id
        )

        let projection = graph.projection(
            lens: .overview,
            focusID: nil,
            presentationMode: .guided
        )

        #expect(projection.focusID == nil)
        #expect(projection.nodes.isEmpty == false)
        #expect(projection.edges.isEmpty)
        #expect(projection.nodes.allSatisfy { $0.emphasis == .related })
    }

    @Test
    func guidedProjectionWithSelectionButNoExpansionStillKeepsEdgesHidden() {
        let root = URL(fileURLWithPath: "/tmp/reposes-tests", isDirectory: true)
        let app = makeNode(id: "app", title: "ReposesApp", kind: .app, root: root)
        let store = makeNode(id: "store", title: "WorkspaceState", kind: .store, root: root)
        let view = makeNode(id: "view", title: "WorkspaceShellView", kind: .view, root: root)

        let graph = SemanticGraph(
            nodes: [app, store, view],
            edges: [
                .init(sourceID: app.id, targetID: store.id, kind: .state, label: nil, weight: 0.92),
                .init(sourceID: store.id, targetID: view.id, kind: .binding, label: nil, weight: 0.81)
            ],
            defaultFocusID: app.id
        )

        let projection = graph.projection(
            lens: .overview,
            selectedNodeID: store.id,
            expandedNodeIDs: [],
            presentationMode: .guided
        )

        #expect(projection.focusID == nil)
        #expect(projection.edges.isEmpty)
    }

    @Test
    func dogfoodProjectionStartsAtOneSelectedCardAndRevealsClickedDepth() {
        let root = URL(fileURLWithPath: "/tmp/reposes-tests", isDirectory: true)
        let app = makeNode(id: "app", title: "ReposesApp", kind: .app, root: root)
        let store = makeNode(id: "store", title: "WorkspaceState", kind: .store, root: root)
        let shell = makeNode(id: "shell", title: "WorkspaceShellView", kind: .view, root: root)
        let inspector = makeNode(id: "inspector", title: "WorkspaceInspectorView", kind: .view, root: root)

        let graph = SemanticGraph(
            nodes: [app, store, shell, inspector],
            edges: [
                .init(sourceID: app.id, targetID: store.id, kind: .state, label: nil, weight: 0.92),
                .init(sourceID: store.id, targetID: shell.id, kind: .binding, label: nil, weight: 0.81),
                .init(sourceID: shell.id, targetID: inspector.id, kind: .structural, label: nil, weight: 0.74)
            ],
            defaultFocusID: app.id
        )

        let collapsed = graph.projection(
            lens: .overview,
            selectedNodeID: app.id,
            expandedNodeIDs: [],
            presentationMode: .dogfood
        )
        #expect(collapsed.nodes.map(\.id) == [app.id])
        #expect(collapsed.edges.isEmpty)

        let expandedApp = graph.projection(
            lens: .overview,
            selectedNodeID: app.id,
            expandedNodeIDs: [app.id],
            presentationMode: .dogfood
        )
        #expect(Set(expandedApp.nodes.map(\.id)) == [app.id, store.id])
        #expect(Set(expandedApp.edges.map(\.id)) == ["app->store:state"])

        let expandedStore = graph.projection(
            lens: .overview,
            selectedNodeID: store.id,
            expandedNodeIDs: [app.id, store.id],
            presentationMode: .dogfood
        )
        #expect(Set(expandedStore.nodes.map(\.id)) == [app.id, store.id, shell.id])
        #expect(Set(expandedStore.edges.map(\.id)) == ["app->store:state", "store->shell:binding"])
        #expect(Set(expandedStore.nodes.map(\.id)).contains(inspector.id) == false)
    }

    @Test
    func directExpandedShowsAllNodesAndEdgesAsFullyOpen() {
        let root = URL(fileURLWithPath: "/tmp/reposes-tests", isDirectory: true)
        let app = makeNode(id: "app", title: "ReposesApp", kind: .app, root: root)
        let store = makeNode(id: "store", title: "WorkspaceState", kind: .store, root: root)
        let view = makeNode(id: "view", title: "WorkspaceShellView", kind: .view, root: root)
        let service = makeNode(id: "service", title: "RepositoryScopeResolver", kind: .service, root: root)

        let graph = SemanticGraph(
            nodes: [app, store, view, service],
            edges: [
                .init(sourceID: app.id, targetID: store.id, kind: .state, label: nil, weight: 0.92),
                .init(sourceID: store.id, targetID: view.id, kind: .binding, label: nil, weight: 0.81),
                .init(sourceID: service.id, targetID: store.id, kind: .usesType, label: nil, weight: 0.68)
            ],
            defaultFocusID: app.id
        )

        let projection = graph.projection(
            lens: .overview,
            selectedNodeID: nil,
            expandedNodeIDs: [],
            presentationMode: .directExpanded
        )

        #expect(Set(projection.nodes.map(\.id)) == Set([app.id, store.id, view.id, service.id]))
        #expect(Set(projection.edges.map(\.id)) == Set(graph.edges.map(\.id)))
        #expect(projection.nodes.allSatisfy { $0.emphasis == .focus })
        #expect(projection.edges.allSatisfy { $0.emphasis == .focus })
    }

    @Test
    func directExpandedUsesTopDownHierarchyAndAvoidsCardOverlap() {
        let root = URL(fileURLWithPath: "/tmp/reposes-tests", isDirectory: true)
        let repo = makeNode(id: "repo", title: "Repo", kind: .module, root: root, relativePath: "")
        let file = makeNode(id: "file", title: "DashboardView", kind: .file, root: root, relativePath: "Sources/DashboardView.swift")
        let app = makeNode(id: "app", title: "ReposesApp", kind: .app, root: root)
        let store = makeNode(id: "store", title: "WorkspaceState", kind: .store, root: root)
        let service = makeNode(id: "service", title: "RepositoryScopeResolver", kind: .service, root: root)
        let view = makeNode(id: "view", title: "WorkspaceShellView", kind: .view, root: root)
        let actor = makeNode(id: "actor", title: "RepositoryActor", kind: .actor, root: root)

        let graph = SemanticGraph(
            nodes: [repo, file, app, store, service, view, actor],
            edges: [
                .init(sourceID: repo.id, targetID: file.id, kind: .contains, label: nil, weight: 0.95),
                .init(sourceID: file.id, targetID: app.id, kind: .declares, label: nil, weight: 0.88),
                .init(sourceID: file.id, targetID: store.id, kind: .declares, label: nil, weight: 0.88),
                .init(sourceID: file.id, targetID: service.id, kind: .declares, label: nil, weight: 0.88),
                .init(sourceID: file.id, targetID: view.id, kind: .declares, label: nil, weight: 0.88),
                .init(sourceID: file.id, targetID: actor.id, kind: .declares, label: nil, weight: 0.88)
            ],
            defaultFocusID: repo.id
        )

        let projection = graph.projection(
            lens: .overview,
            selectedNodeID: nil,
            expandedNodeIDs: [],
            presentationMode: .directExpanded
        )
        let positions = Dictionary(uniqueKeysWithValues: projection.nodes.map { ($0.id, $0.position) })
        let scene = SemanticCanvasSceneBuilder().build(from: projection)

        #expect((positions[repo.id]?.y ?? .zero) < (positions[file.id]?.y ?? .zero))
        #expect((positions[file.id]?.y ?? .zero) < (positions[store.id]?.y ?? .zero))
        #expect(abs(positions[repo.id]?.x ?? 1) < 1)

        let rects = Dictionary(uniqueKeysWithValues: scene.nodes.map { ($0.id, $0.worldRect) })
        let declarationIDs = [app.id, store.id, service.id, view.id, actor.id]
        for lhsIndex in declarationIDs.indices {
            let lhsID = declarationIDs[lhsIndex]
            for rhsID in declarationIDs.dropFirst(lhsIndex + 1) {
                #expect(rects[lhsID]?.intersects(rects[rhsID] ?? .null) == false)
            }
        }
    }

    @Test
    func directExpandedThinsRelationshipEdgesForLargeGraphs() {
        let root = URL(fileURLWithPath: "/tmp/reposes-tests", isDirectory: true)
        let repo = makeNode(id: "repo", title: "Repo", kind: .module, root: root, relativePath: "")
        let nodes = (0..<120).map { index in
            makeNode(
                id: "symbol-\(index)",
                title: "Symbol\(index)",
                kind: index.isMultiple(of: 3) ? .view : .service,
                root: root,
                relativePath: "Sources/Feature\(index / 12)/Symbol\(index).swift"
            )
        }
        let hierarchyEdges = nodes.map { node in
            SemanticEdge(sourceID: repo.id, targetID: node.id, kind: .contains, label: nil, weight: 0.95)
        }
        let relationshipEdges = nodes.dropFirst().map { node in
            SemanticEdge(sourceID: node.id, targetID: nodes[0].id, kind: .usesType, label: nil, weight: 0.72)
        }

        let graph = SemanticGraph(
            nodes: [repo] + nodes,
            edges: hierarchyEdges + relationshipEdges,
            defaultFocusID: repo.id
        )

        let projection = graph.projection(
            lens: .overview,
            selectedNodeID: nil,
            expandedNodeIDs: [],
            presentationMode: .directExpanded
        )
        let projectedRelationshipEdges = projection.edges.filter { $0.edge.kind == .usesType }

        #expect(projection.edges.count < graph.edges.count)
        #expect(projectedRelationshipEdges.count <= 6)
        #expect(Set(projection.edges.filter { $0.edge.kind == .contains }.map(\.id)) == Set(hierarchyEdges.map(\.id)))
    }

    @Test
    func directExpandedSelectionKeepsBranchVisibleAndDimsUnrelatedNodes() {
        let root = URL(fileURLWithPath: "/tmp/reposes-tests", isDirectory: true)
        let repo = makeNode(id: "repo", title: "Repo", kind: .module, root: root, relativePath: "")
        let file = makeNode(id: "file", title: "DashboardView", kind: .file, root: root, relativePath: "Sources/DashboardView.swift")
        let store = makeNode(id: "store", title: "WorkspaceState", kind: .store, root: root)
        let view = makeNode(id: "view", title: "WorkspaceShellView", kind: .view, root: root)
        let detail = makeNode(id: "detail", title: "WorkspaceDetailView", kind: .view, root: root)
        let unrelated = makeNode(id: "unrelated", title: "RepositoryScopeResolver", kind: .service, root: root, relativePath: "Sources/RepositoryScopeResolver.swift")

        let graph = SemanticGraph(
            nodes: [repo, file, store, view, detail, unrelated],
            edges: [
                .init(sourceID: repo.id, targetID: file.id, kind: .structural, label: nil, weight: 1),
                .init(sourceID: file.id, targetID: store.id, kind: .structural, label: nil, weight: 1),
                .init(sourceID: store.id, targetID: view.id, kind: .binding, label: nil, weight: 0.86),
                .init(sourceID: view.id, targetID: detail.id, kind: .state, label: nil, weight: 0.8)
            ],
            defaultFocusID: repo.id
        )

        let projection = graph.projection(
            lens: .overview,
            selectedNodeID: store.id,
            expandedNodeIDs: [],
            presentationMode: .directExpanded
        )
        let nodesByID = Dictionary(uniqueKeysWithValues: projection.nodes.map { ($0.id, $0.emphasis) })
        let edgesByID = Dictionary(uniqueKeysWithValues: projection.edges.map { ($0.id, $0.emphasis) })

        #expect(projection.focusID == store.id)
        #expect(nodesByID[store.id] == .focus)
        #expect(nodesByID[repo.id] == .related)
        #expect(nodesByID[file.id] == .related)
        #expect(nodesByID[view.id] == .related)
        #expect(nodesByID[detail.id] == .related)
        #expect(nodesByID[unrelated.id] == .context)
        #expect(edgesByID["file->store:structural"] == .focus)
        #expect(edgesByID["repo->file:structural"] == .related)
        #expect(edgesByID["store->view:binding"] == .focus)
        #expect(edgesByID["view->detail:state"] == .related)
    }

    @Test
    func directExpandedMindMapCentersSelectionAndUsesRadialSpread() {
        let root = URL(fileURLWithPath: "/tmp/reposes-tests", isDirectory: true)
        let repo = makeNode(id: "repo", title: "Repo", kind: .module, root: root, relativePath: "")
        let file = makeNode(id: "file", title: "DashboardView", kind: .file, root: root, relativePath: "Sources/DashboardView.swift")
        let app = makeNode(id: "app", title: "ReposesApp", kind: .app, root: root)
        let store = makeNode(id: "store", title: "WorkspaceState", kind: .store, root: root)
        let service = makeNode(id: "service", title: "RepositoryScopeResolver", kind: .service, root: root)
        let view = makeNode(id: "view", title: "WorkspaceShellView", kind: .view, root: root)
        let actor = makeNode(id: "actor", title: "RepositoryActor", kind: .actor, root: root)

        let graph = SemanticGraph(
            nodes: [repo, file, app, store, service, view, actor],
            edges: [
                .init(sourceID: repo.id, targetID: file.id, kind: .contains, label: nil, weight: 0.95),
                .init(sourceID: file.id, targetID: app.id, kind: .declares, label: nil, weight: 0.88),
                .init(sourceID: file.id, targetID: store.id, kind: .declares, label: nil, weight: 0.88),
                .init(sourceID: file.id, targetID: service.id, kind: .declares, label: nil, weight: 0.88),
                .init(sourceID: file.id, targetID: view.id, kind: .declares, label: nil, weight: 0.88),
                .init(sourceID: file.id, targetID: actor.id, kind: .declares, label: nil, weight: 0.88)
            ],
            defaultFocusID: store.id
        )

        let projection = graph.projection(
            lens: .overview,
            selectedNodeID: store.id,
            expandedNodeIDs: [],
            presentationMode: .directExpanded,
            layoutStyle: .mindMap
        )
        var positions: [String: CGPoint] = [:]
        for placement in projection.nodes {
            if positions[placement.id] == nil {
                positions[placement.id] = placement.position
            }
        }
        let minX = projection.nodes.map(\.position.x).min() ?? 0
        let maxX = projection.nodes.map(\.position.x).max() ?? 0
        let filePoint = positions[file.id] ?? .zero
        let storePoint = positions[store.id] ?? .zero
        let fileRadius = sqrt((filePoint.x * filePoint.x) + (filePoint.y * filePoint.y))
        let storeRadius = sqrt((storePoint.x * storePoint.x) + (storePoint.y * storePoint.y))
        let scene = SemanticCanvasSceneBuilder().build(from: projection)
        let rectsByID = Dictionary(uniqueKeysWithValues: scene.nodes.map { ($0.id, $0.worldRect) })
        let ids = [repo.id, file.id, app.id, store.id, service.id, view.id, actor.id]

        #expect(Set(projection.nodes.map(\.id)).count == projection.nodes.count)
        #expect(abs(positions[repo.id]?.x ?? 10) < 1)
        #expect(abs(positions[repo.id]?.y ?? 10) < 1)
        #expect(fileRadius > 120)
        #expect(storeRadius > fileRadius + 40)
        #expect(minX < -100)
        #expect(maxX > 100)
        for lhsIndex in ids.indices {
            let lhsID = ids[lhsIndex]
            for rhsID in ids.dropFirst(lhsIndex + 1) {
                #expect(rectsByID[lhsID]?.intersects(rectsByID[rhsID] ?? .null) == false)
            }
        }
    }

    @Test
    func mindMapHierarchyCapsWideBranchDepthExpansion() {
        let root = URL(fileURLWithPath: "/tmp/reposes-tests", isDirectory: true)
        let repo = makeNode(id: "repo", title: "Repo", kind: .module, root: root, relativePath: "")
        let file = makeNode(id: "file", title: "DashboardView.swift", kind: .file, root: root, relativePath: "Sources/DashboardView.swift")
        let childViews = (0..<12).map { index in
            makeNode(
                id: "view-\(index)",
                title: "Subview\(index)",
                kind: .view,
                root: root,
                relativePath: "Sources/DashboardView.swift"
            )
        }

        let graph = SemanticGraph(
            nodes: [repo, file] + childViews,
            edges: [.init(sourceID: repo.id, targetID: file.id, kind: .contains, label: nil, weight: 1)]
                + childViews.enumerated().map { index, child in
                    .init(
                        sourceID: file.id,
                        targetID: child.id,
                        kind: .declares,
                        label: nil,
                        weight: max(0.72, 1.0 - (Double(index) * 0.01))
                    )
                },
            defaultFocusID: repo.id
        )

        let projection = graph.projection(
            lens: .overview,
            selectedNodeID: nil,
            expandedNodeIDs: [],
            presentationMode: .directExpanded,
            layoutStyle: .mindMap
        )
        let positions = Dictionary(uniqueKeysWithValues: projection.nodes.map { ($0.id, $0.position) })
        let fileRadius = radius(for: positions[file.id] ?? .zero)
        let childRadii = childViews.map { radius(for: positions[$0.id] ?? .zero) }
        let maxChildJump = (childRadii.max() ?? fileRadius) - fileRadius
        let minChildJump = (childRadii.min() ?? fileRadius) - fileRadius

        #expect(fileRadius > 120)
        #expect(minChildJump > 30)
        #expect(maxChildJump < 270)
    }

    private func radius(for point: CGPoint) -> CGFloat {
        sqrt((point.x * point.x) + (point.y * point.y))
    }

    @Test
    func simpleModeShowsFileTreePlusTopLevelSemanticDeclarations() {
        let root = URL(fileURLWithPath: "/tmp/reposes-tests", isDirectory: true)
        let repo = makeNode(id: "repo", title: "Repo", kind: .module, root: root)
        let sources = makeNode(id: "sources", title: "Sources", kind: .module, root: root)
        let file = makeNode(id: "file", title: "A.swift", kind: .file, root: root)
        let model = makeNode(id: "model", title: "A", kind: .model, root: root)
        let method = makeNode(id: "method", title: "run()", kind: .model, root: root)

        let graph = SemanticGraph(
            nodes: [repo, sources, file, model, method],
            edges: [
                .init(sourceID: repo.id, targetID: sources.id, kind: .structural, label: nil, weight: 1),
                .init(sourceID: sources.id, targetID: file.id, kind: .structural, label: nil, weight: 1),
                .init(sourceID: file.id, targetID: model.id, kind: .structural, label: nil, weight: 1),
                .init(sourceID: model.id, targetID: method.id, kind: .structural, label: nil, weight: 1),
                .init(sourceID: model.id, targetID: repo.id, kind: .usesType, label: "Uses", weight: 0.8)
            ],
            defaultFocusID: repo.id
        )

        let projection = graph.projection(
            lens: .dependencies,
            selectedNodeID: nil,
            expandedNodeIDs: [],
            presentationMode: .simple
        )

        #expect(Set(projection.nodes.map(\.id)) == Set([repo.id, sources.id, file.id, model.id]))
        #expect(Set(projection.edges.map(\.id)) == Set([
            "repo->sources:structural",
            "sources->file:structural",
            "file->model:structural"
        ]))
        #expect(Set(projection.nodes.map(\.id)).contains(method.id) == false)
    }

    @Test
    func projectionDoesNotReassignFocusWhenRequestedFocusIsMissing() {
        let root = URL(fileURLWithPath: "/tmp/reposes-tests", isDirectory: true)
        let app = makeNode(id: "app", title: "ReposesApp", kind: .app, root: root)
        let view = makeNode(id: "view", title: "SemanticGraphView", kind: .view, root: root)
        let actor = makeNode(id: "actor", title: "RepositoryIndexActor", kind: .actor, root: root)

        let graph = SemanticGraph(
            nodes: [app, view, actor],
            edges: [
                .init(sourceID: app.id, targetID: view.id, kind: .state, label: "State", weight: 0.84),
                .init(sourceID: actor.id, targetID: view.id, kind: .async, label: "Async", weight: 0.72)
            ],
            defaultFocusID: app.id
        )

        let projection = graph.projection(
            lens: .swiftUI,
            focusID: "missing-focus",
            presentationMode: .expanded
        )

        #expect(projection.focusID == nil)
    }

    @Test
    func guidedRevealKeepsExistingNodeAnchorsStable() {
        let root = URL(fileURLWithPath: "/tmp/reposes-tests", isDirectory: true)
        let focus = makeNode(id: "focus", title: "WorkspaceState", kind: .store, root: root)
        let peerA = makeNode(id: "peer-a", title: "WorkspaceShellView", kind: .view, root: root)
        let peerB = makeNode(id: "peer-b", title: "RepositoryScopeResolver", kind: .service, root: root)
        let peerC = makeNode(id: "peer-c", title: "RecentWorkspace", kind: .model, root: root)
        let revealed = makeNode(id: "revealed", title: "UserActor", kind: .actor, root: root)

        let graph = SemanticGraph(
            nodes: [focus, peerA, peerB, peerC, revealed],
            edges: [
                .init(sourceID: peerA.id, targetID: peerB.id, kind: .state, label: nil, weight: 0.92),
                .init(sourceID: peerB.id, targetID: peerC.id, kind: .usesType, label: nil, weight: 0.84),
                .init(sourceID: focus.id, targetID: revealed.id, kind: .async, label: nil, weight: 0.34)
            ],
            defaultFocusID: focus.id
        )

        let collapsed = graph.projection(
            lens: .overview,
            selectedNodeID: focus.id,
            expandedNodeIDs: [],
            presentationMode: .guided
        )
        let expanded = graph.projection(
            lens: .overview,
            selectedNodeID: focus.id,
            expandedNodeIDs: [focus.id],
            presentationMode: .guided
        )

        let collapsedPositions = Dictionary(uniqueKeysWithValues: collapsed.nodes.map { ($0.id, $0.position) })
        let expandedPositions = Dictionary(uniqueKeysWithValues: expanded.nodes.map { ($0.id, $0.position) })

        #expect(collapsedPositions[focus.id] == expandedPositions[focus.id])
        #expect(collapsedPositions[peerA.id] == expandedPositions[peerA.id])
        #expect(collapsedPositions[peerB.id] == expandedPositions[peerB.id])
        #expect(collapsedPositions[peerC.id] == expandedPositions[peerC.id])
        #expect(collapsedPositions[revealed.id] == nil)
        #expect(expandedPositions[revealed.id] != nil)
    }

    @Test
    func connectionsExposeDirectionKindAndWeightOrdering() {
        let root = URL(fileURLWithPath: "/tmp/reposes-tests", isDirectory: true)
        let focus = makeNode(id: "focus", title: "WorkspaceState", kind: .store, root: root)
        let store = makeNode(id: "store", title: "SessionStore", kind: .store, root: root)
        let service = makeNode(id: "service", title: "RepositoryService", kind: .service, root: root)

        let graph = SemanticGraph(
            nodes: [focus, store, service],
            edges: [
                .init(sourceID: focus.id, targetID: store.id, kind: .state, label: "State", weight: 0.91),
                .init(sourceID: service.id, targetID: focus.id, kind: .async, label: "Async", weight: 0.74)
            ],
            defaultFocusID: focus.id
        )

        let connections = graph.connections(for: focus.id)

        #expect(connections.map(\.nodeTitle) == ["SessionStore", "RepositoryService"])
        #expect(connections.first?.direction == .outgoing)
        #expect(connections.first?.edgeKind == .state)
        #expect(connections.last?.direction == .incoming)
    }

    private func makeNode(
        id: String,
        title: String,
        kind: SemanticNodeKind,
        root: URL,
        relativePath: String? = nil
    ) -> SemanticNode {
        let resolvedRelativePath = relativePath ?? "Sources/\(title).swift"
        let fileURL = root.appending(path: resolvedRelativePath.isEmpty ? "\(title).swift" : resolvedRelativePath)
        return SemanticNode(
            id: id,
            title: title,
            kind: kind,
            relativePath: resolvedRelativePath,
            fileURL: fileURL,
            location: nil,
            signature: nil,
            badges: [],
            declarations: [],
            declarationSectionTitle: nil,
            properties: [],
            methods: [],
            evidence: []
        )
    }

    private func makeAnimalWorkspace() throws -> URL {
        let rootURL = FileManager.default.temporaryDirectory
            .appending(path: UUID().uuidString, directoryHint: .isDirectory)

        try FileManager.default.createDirectory(at: rootURL, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(
            at: rootURL.appending(path: ".git", directoryHint: .isDirectory),
            withIntermediateDirectories: true
        )
        try FileManager.default.createDirectory(
            at: rootURL.appending(path: "Sources", directoryHint: .isDirectory),
            withIntermediateDirectories: true
        )

        let files: [String: String] = [
            "Sources/Bird.swift": "struct Bird { let wingspan: Double }\n",
            "Sources/Cat.swift": "struct Cat { let lives: Int }\n",
            "Sources/Dog.swift": "struct Dog { let breed: String }\n"
        ]

        for (relativePath, content) in files {
            let fileURL = rootURL.appending(path: relativePath)
            FileManager.default.createFile(
                atPath: fileURL.path,
                contents: Data(content.utf8)
            )
        }

        return rootURL
    }
}
