import Foundation

public enum AppleSDKConceptFamily: String, CaseIterable, Hashable, Codable, Sendable {
    case swiftUI
    case stateFlow
    case concurrency
    case persistence
    case commerce
    case cloud
    case maps
    case location
    case media
}

public struct AppleSDKModuleDescriptor: Hashable, Codable, Sendable {
    public let moduleName: String
    public let defaultRoles: Set<CodeEntityRole>
    public let families: Set<AppleSDKConceptFamily>
}

public struct AppleSDKConceptDescriptor: Hashable, Codable, Sendable {
    public let moduleName: String
    public let symbolName: String
    public let kind: CodeEntityKind
    public let roles: Set<CodeEntityRole>
    public let families: Set<AppleSDKConceptFamily>
    public let relationHints: Set<CodeRelationKind>
    public let isPropertyWrapperLike: Bool
}

public struct AppleSDKConceptRegistry: Sendable {
    public static let `default` = AppleSDKConceptRegistry(
        modules: [
            .init(moduleName: "SwiftUI", defaultRoles: [.externalModule, .swiftUI], families: [.swiftUI, .stateFlow]),
            .init(moduleName: "Combine", defaultRoles: [.externalModule, .publisherBridge], families: [.stateFlow]),
            .init(moduleName: "Observation", defaultRoles: [.externalModule, .observableModel], families: [.stateFlow]),
            .init(moduleName: "_Concurrency", defaultRoles: [.externalModule, .concurrencyBoundary], families: [.concurrency]),
            .init(moduleName: "SwiftData", defaultRoles: [.externalModule, .repository], families: [.persistence, .stateFlow]),
            .init(moduleName: "CoreData", defaultRoles: [.externalModule, .repository], families: [.persistence]),
            .init(moduleName: "StoreKit", defaultRoles: [.externalModule, .service], families: [.commerce, .stateFlow]),
            .init(moduleName: "CloudKit", defaultRoles: [.externalModule, .service], families: [.cloud]),
            .init(moduleName: "MapKit", defaultRoles: [.externalModule, .service], families: [.maps, .stateFlow]),
            .init(moduleName: "CoreLocation", defaultRoles: [.externalModule, .service], families: [.location]),
            .init(moduleName: "AVFoundation", defaultRoles: [.externalModule, .service], families: [.media]),
        ],
        concepts: [
            .init(moduleName: "Combine", symbolName: "AnyPublisher", kind: .structDecl, roles: [.publisherBridge], families: [.stateFlow], relationHints: [.stateFlow], isPropertyWrapperLike: false),
            .init(moduleName: "Combine", symbolName: "Publisher", kind: .protocolDecl, roles: [.publisherBridge], families: [.stateFlow], relationHints: [.stateFlow], isPropertyWrapperLike: false),
            .init(moduleName: "Combine", symbolName: "PassthroughSubject", kind: .classDecl, roles: [.publisherBridge], families: [.stateFlow], relationHints: [.stateFlow], isPropertyWrapperLike: false),
            .init(moduleName: "Combine", symbolName: "CurrentValueSubject", kind: .classDecl, roles: [.publisherBridge], families: [.stateFlow], relationHints: [.stateFlow], isPropertyWrapperLike: false),
            .init(moduleName: "Combine", symbolName: "Published", kind: .structDecl, roles: [], families: [.stateFlow], relationHints: [.stateFlow, .usesWrapper], isPropertyWrapperLike: true),
            .init(moduleName: "Combine", symbolName: "ObservableObject", kind: .protocolDecl, roles: [.observableModel], families: [.stateFlow], relationHints: [.stateFlow], isPropertyWrapperLike: false),

            .init(moduleName: "SwiftUI", symbolName: "PreferenceKey", kind: .protocolDecl, roles: [.sdkType, .viewModifier], families: [.swiftUI, .stateFlow], relationHints: [.stateFlow], isPropertyWrapperLike: false),
            .init(moduleName: "SwiftUI", symbolName: "ViewModifier", kind: .protocolDecl, roles: [.sdkType, .viewModifier], families: [.swiftUI, .stateFlow], relationHints: [.stateFlow], isPropertyWrapperLike: false),
            .init(moduleName: "SwiftUI", symbolName: "DynamicProperty", kind: .protocolDecl, roles: [.sdkType, .environmentProvider], families: [.swiftUI, .stateFlow], relationHints: [.stateFlow], isPropertyWrapperLike: false),
            .init(moduleName: "SwiftUI", symbolName: "EnvironmentValues", kind: .structDecl, roles: [.sdkType, .environmentProvider], families: [.swiftUI, .stateFlow], relationHints: [.stateFlow], isPropertyWrapperLike: false),
            .init(moduleName: "SwiftUI", symbolName: "Scene", kind: .protocolDecl, roles: [.sdkType, .sceneRoot], families: [.swiftUI, .stateFlow], relationHints: [.stateFlow], isPropertyWrapperLike: false),
            .init(moduleName: "SwiftUI", symbolName: "WindowGroup", kind: .structDecl, roles: [.sdkType, .sceneRoot], families: [.swiftUI, .stateFlow], relationHints: [.stateFlow], isPropertyWrapperLike: false),
            .init(moduleName: "SwiftUI", symbolName: "NavigationStack", kind: .structDecl, roles: [.sdkType, .navigationDestination], families: [.swiftUI, .stateFlow], relationHints: [.stateFlow], isPropertyWrapperLike: false),
            .init(moduleName: "SwiftUI", symbolName: "NavigationSplitView", kind: .structDecl, roles: [.sdkType, .navigationDestination], families: [.swiftUI, .stateFlow], relationHints: [.stateFlow], isPropertyWrapperLike: false),
            .init(moduleName: "SwiftUI", symbolName: "TabView", kind: .structDecl, roles: [.sdkType], families: [.swiftUI, .stateFlow], relationHints: [.stateFlow], isPropertyWrapperLike: false),
            .init(moduleName: "SwiftUI", symbolName: "Binding", kind: .structDecl, roles: [.bindingOwner], families: [.swiftUI, .stateFlow], relationHints: [.bindingTo, .stateFlow], isPropertyWrapperLike: true),
            .init(moduleName: "SwiftUI", symbolName: "State", kind: .structDecl, roles: [.bindingOwner], families: [.swiftUI, .stateFlow], relationHints: [.stateFlow, .usesWrapper], isPropertyWrapperLike: true),
            .init(moduleName: "SwiftUI", symbolName: "StateObject", kind: .structDecl, roles: [.observableModel], families: [.swiftUI, .stateFlow], relationHints: [.stateFlow, .usesWrapper], isPropertyWrapperLike: true),
            .init(moduleName: "SwiftUI", symbolName: "ObservedObject", kind: .structDecl, roles: [.observableModel], families: [.swiftUI, .stateFlow], relationHints: [.stateFlow, .usesWrapper], isPropertyWrapperLike: true),
            .init(moduleName: "SwiftUI", symbolName: "EnvironmentObject", kind: .structDecl, roles: [.environmentProvider], families: [.swiftUI, .stateFlow], relationHints: [.stateFlow, .usesWrapper], isPropertyWrapperLike: true),
            .init(moduleName: "SwiftUI", symbolName: "Bindable", kind: .structDecl, roles: [.bindingOwner], families: [.swiftUI, .stateFlow], relationHints: [.stateFlow, .usesWrapper], isPropertyWrapperLike: true),
            .init(moduleName: "SwiftUI", symbolName: "Environment", kind: .structDecl, roles: [.sdkType, .environmentProvider], families: [.swiftUI, .stateFlow], relationHints: [.stateFlow, .usesWrapper], isPropertyWrapperLike: true),
            .init(moduleName: "SwiftUI", symbolName: "AppStorage", kind: .structDecl, roles: [.sdkType], families: [.swiftUI, .stateFlow], relationHints: [.stateFlow, .usesWrapper], isPropertyWrapperLike: true),
            .init(moduleName: "SwiftUI", symbolName: "SceneStorage", kind: .structDecl, roles: [.sdkType], families: [.swiftUI, .stateFlow], relationHints: [.stateFlow, .usesWrapper], isPropertyWrapperLike: true),
            .init(moduleName: "SwiftUI", symbolName: "FocusState", kind: .structDecl, roles: [.sdkType], families: [.swiftUI, .stateFlow], relationHints: [.stateFlow, .usesWrapper], isPropertyWrapperLike: true),
            .init(moduleName: "SwiftUI", symbolName: "Namespace", kind: .structDecl, roles: [.sdkType], families: [.swiftUI, .stateFlow], relationHints: [.stateFlow, .usesWrapper], isPropertyWrapperLike: true),
            .init(moduleName: "SwiftUI", symbolName: "GestureState", kind: .structDecl, roles: [.sdkType], families: [.swiftUI, .stateFlow], relationHints: [.stateFlow, .usesWrapper], isPropertyWrapperLike: true),
            .init(moduleName: "SwiftUI", symbolName: "ScaledMetric", kind: .structDecl, roles: [.sdkType], families: [.swiftUI, .stateFlow], relationHints: [.stateFlow, .usesWrapper], isPropertyWrapperLike: true),
            .init(moduleName: "SwiftUI", symbolName: "FocusedValue", kind: .structDecl, roles: [.sdkType, .environmentProvider], families: [.swiftUI, .stateFlow], relationHints: [.stateFlow, .usesWrapper], isPropertyWrapperLike: true),
            .init(moduleName: "SwiftUI", symbolName: "FocusedBinding", kind: .structDecl, roles: [.sdkType, .bindingOwner], families: [.swiftUI, .stateFlow], relationHints: [.bindingTo, .stateFlow, .usesWrapper], isPropertyWrapperLike: true),
            .init(moduleName: "SwiftUI", symbolName: "AccessibilityFocusState", kind: .structDecl, roles: [.sdkType], families: [.swiftUI, .stateFlow], relationHints: [.stateFlow, .usesWrapper], isPropertyWrapperLike: true),
            .init(moduleName: "SwiftUI", symbolName: "PreviewProvider", kind: .protocolDecl, roles: [.sdkType], families: [.swiftUI, .stateFlow], relationHints: [.stateFlow], isPropertyWrapperLike: false),

            .init(moduleName: "Observation", symbolName: "Observable", kind: .protocolDecl, roles: [.sdkType, .observableModel], families: [.stateFlow], relationHints: [.stateFlow], isPropertyWrapperLike: false),
            .init(moduleName: "Observation", symbolName: "ObservationIgnored", kind: .structDecl, roles: [.sdkType], families: [.stateFlow], relationHints: [.usesWrapper], isPropertyWrapperLike: true),

            .init(moduleName: "SwiftData", symbolName: "Query", kind: .structDecl, roles: [.sdkType], families: [.persistence, .stateFlow], relationHints: [.stateFlow, .usesWrapper], isPropertyWrapperLike: true),
            .init(moduleName: "SwiftData", symbolName: "ModelContext", kind: .classDecl, roles: [.sdkType, .repository], families: [.persistence], relationHints: [.usesType], isPropertyWrapperLike: false),
            .init(moduleName: "SwiftData", symbolName: "FetchDescriptor", kind: .structDecl, roles: [.sdkType], families: [.persistence], relationHints: [.usesType], isPropertyWrapperLike: false),

            .init(moduleName: "CoreData", symbolName: "NSManagedObject", kind: .classDecl, roles: [.sdkType, .model], families: [.persistence], relationHints: [.usesType], isPropertyWrapperLike: false),
            .init(moduleName: "CoreData", symbolName: "NSPersistentContainer", kind: .classDecl, roles: [.sdkType, .repository], families: [.persistence], relationHints: [.usesType], isPropertyWrapperLike: false),
            .init(moduleName: "CoreData", symbolName: "NSFetchRequest", kind: .classDecl, roles: [.sdkType], families: [.persistence], relationHints: [.usesType], isPropertyWrapperLike: false),

            .init(moduleName: "StoreKit", symbolName: "Product", kind: .structDecl, roles: [.sdkType, .service], families: [.commerce, .stateFlow], relationHints: [.stateFlow], isPropertyWrapperLike: false),
            .init(moduleName: "StoreKit", symbolName: "Transaction", kind: .structDecl, roles: [.sdkType, .service], families: [.commerce, .stateFlow], relationHints: [.stateFlow], isPropertyWrapperLike: false),
            .init(moduleName: "StoreKit", symbolName: "StoreView", kind: .structDecl, roles: [.sdkType, .swiftUI], families: [.commerce, .swiftUI, .stateFlow], relationHints: [.stateFlow], isPropertyWrapperLike: false),

            .init(moduleName: "CloudKit", symbolName: "CKContainer", kind: .classDecl, roles: [.sdkType, .service], families: [.cloud], relationHints: [.usesType], isPropertyWrapperLike: false),
            .init(moduleName: "CloudKit", symbolName: "CKDatabase", kind: .classDecl, roles: [.sdkType, .repository], families: [.cloud], relationHints: [.usesType], isPropertyWrapperLike: false),
            .init(moduleName: "CloudKit", symbolName: "CKRecord", kind: .classDecl, roles: [.sdkType, .model], families: [.cloud], relationHints: [.usesType], isPropertyWrapperLike: false),

            .init(moduleName: "MapKit", symbolName: "Map", kind: .structDecl, roles: [.sdkType, .swiftUI, .navigationDestination], families: [.maps, .swiftUI, .stateFlow], relationHints: [.stateFlow], isPropertyWrapperLike: false),
            .init(moduleName: "MapKit", symbolName: "MKMapView", kind: .classDecl, roles: [.sdkType, .service], families: [.maps], relationHints: [.usesType], isPropertyWrapperLike: false),
            .init(moduleName: "MapKit", symbolName: "MKCoordinateRegion", kind: .structDecl, roles: [.sdkType], families: [.maps, .stateFlow], relationHints: [.stateFlow], isPropertyWrapperLike: false),

            .init(moduleName: "CoreLocation", symbolName: "CLLocationManager", kind: .classDecl, roles: [.sdkType, .service], families: [.location], relationHints: [.usesType], isPropertyWrapperLike: false),
            .init(moduleName: "CoreLocation", symbolName: "CLLocation", kind: .classDecl, roles: [.sdkType, .model], families: [.location], relationHints: [.usesType], isPropertyWrapperLike: false),
            .init(moduleName: "CoreLocation", symbolName: "CLAuthorizationStatus", kind: .enumDecl, roles: [.sdkType], families: [.location], relationHints: [.usesType], isPropertyWrapperLike: false),

            .init(moduleName: "AVFoundation", symbolName: "AVPlayer", kind: .classDecl, roles: [.sdkType, .service], families: [.media, .stateFlow], relationHints: [.stateFlow], isPropertyWrapperLike: false),
            .init(moduleName: "AVFoundation", symbolName: "AVAudioSession", kind: .classDecl, roles: [.sdkType, .service], families: [.media], relationHints: [.usesType], isPropertyWrapperLike: false),
            .init(moduleName: "AVFoundation", symbolName: "AVCaptureSession", kind: .classDecl, roles: [.sdkType, .service], families: [.media], relationHints: [.usesType], isPropertyWrapperLike: false),

            .init(moduleName: "_Concurrency", symbolName: "Task", kind: .structDecl, roles: [.concurrencyBoundary], families: [.concurrency], relationHints: [.asyncBoundary], isPropertyWrapperLike: false),
            .init(moduleName: "_Concurrency", symbolName: "TaskGroup", kind: .structDecl, roles: [.concurrencyBoundary, .sdkType], families: [.concurrency], relationHints: [.asyncBoundary], isPropertyWrapperLike: false),
            .init(moduleName: "_Concurrency", symbolName: "ThrowingTaskGroup", kind: .structDecl, roles: [.concurrencyBoundary, .sdkType], families: [.concurrency], relationHints: [.asyncBoundary], isPropertyWrapperLike: false),
            .init(moduleName: "_Concurrency", symbolName: "MainActor", kind: .actorDecl, roles: [.concurrencyBoundary], families: [.concurrency], relationHints: [.asyncBoundary], isPropertyWrapperLike: false),
            .init(moduleName: "_Concurrency", symbolName: "AsyncStream", kind: .structDecl, roles: [.concurrencyBoundary], families: [.concurrency], relationHints: [.asyncBoundary], isPropertyWrapperLike: false),
            .init(moduleName: "_Concurrency", symbolName: "AsyncThrowingStream", kind: .structDecl, roles: [.concurrencyBoundary], families: [.concurrency], relationHints: [.asyncBoundary], isPropertyWrapperLike: false),
            .init(moduleName: "_Concurrency", symbolName: "AsyncSequence", kind: .protocolDecl, roles: [.concurrencyBoundary], families: [.concurrency], relationHints: [.asyncBoundary], isPropertyWrapperLike: false),
            .init(moduleName: "_Concurrency", symbolName: "AsyncIteratorProtocol", kind: .protocolDecl, roles: [.concurrencyBoundary, .sdkType], families: [.concurrency], relationHints: [.asyncBoundary], isPropertyWrapperLike: false),
            .init(moduleName: "_Concurrency", symbolName: "CheckedContinuation", kind: .structDecl, roles: [.concurrencyBoundary], families: [.concurrency], relationHints: [.asyncBoundary], isPropertyWrapperLike: false),
            .init(moduleName: "_Concurrency", symbolName: "CheckedThrowingContinuation", kind: .structDecl, roles: [.concurrencyBoundary, .sdkType], families: [.concurrency], relationHints: [.asyncBoundary], isPropertyWrapperLike: false),
            .init(moduleName: "_Concurrency", symbolName: "UnsafeContinuation", kind: .structDecl, roles: [.concurrencyBoundary], families: [.concurrency], relationHints: [.asyncBoundary], isPropertyWrapperLike: false),
            .init(moduleName: "_Concurrency", symbolName: "UnsafeThrowingContinuation", kind: .structDecl, roles: [.concurrencyBoundary, .sdkType], families: [.concurrency], relationHints: [.asyncBoundary], isPropertyWrapperLike: false),
            .init(moduleName: "_Concurrency", symbolName: "CancellationError", kind: .structDecl, roles: [.concurrencyBoundary, .sdkType], families: [.concurrency], relationHints: [.asyncBoundary], isPropertyWrapperLike: false),
            .init(moduleName: "_Concurrency", symbolName: "Sendable", kind: .protocolDecl, roles: [.concurrencyBoundary, .sdkType, .sendableType], families: [.concurrency], relationHints: [.asyncBoundary], isPropertyWrapperLike: false),
        ]
    )

    let modules: [AppleSDKModuleDescriptor]
    let concepts: [AppleSDKConceptDescriptor]

    private let modulesByName: [String: AppleSDKModuleDescriptor]
    private let conceptsBySymbolName: [String: AppleSDKConceptDescriptor]

    init(modules: [AppleSDKModuleDescriptor], concepts: [AppleSDKConceptDescriptor]) {
        self.modules = modules
        self.concepts = concepts
        modulesByName = Dictionary(uniqueKeysWithValues: modules.map { ($0.moduleName, $0) })
        conceptsBySymbolName = Dictionary(uniqueKeysWithValues: concepts.map { ($0.symbolName, $0) })
    }

    func module(named name: String) -> AppleSDKModuleDescriptor? {
        modulesByName[name]
    }

    public func concept(symbolName: String) -> AppleSDKConceptDescriptor? {
        conceptsBySymbolName[symbolName]
    }

    public func moduleImportRoles(for moduleName: String) -> Set<CodeEntityRole> {
        module(named: moduleName)?.defaultRoles ?? [.externalModule]
    }

    public func hasImportedModule(
        in importedModules: Set<String>,
        family: AppleSDKConceptFamily
    ) -> Bool {
        importedModules.contains { moduleName in
            module(named: moduleName)?.families.contains(family) == true
        }
    }

    public func isPropertyWrapperLike(symbolName: String) -> Bool {
        concept(symbolName: symbolName)?.isPropertyWrapperLike == true
    }

    public func defaultRelationKind(for symbolName: String) -> CodeRelationKind? {
        let hints = concept(symbolName: symbolName)?.relationHints ?? []
        if hints.contains(.asyncBoundary) { return .asyncBoundary }
        if hints.contains(.bindingTo) { return .bindingTo }
        if hints.contains(.stateFlow) { return .stateFlow }
        return nil
    }

}
