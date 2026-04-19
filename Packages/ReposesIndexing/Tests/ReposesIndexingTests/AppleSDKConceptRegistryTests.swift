import Foundation
import Testing
@testable import ReposesRepositoryModel

@Suite("Apple SDK Concept Registry")
struct AppleSDKConceptRegistryTests {
    @Test
    func registryResolvesCoreModulesAndRepresentativeSymbols() throws {
        let registry = AppleSDKConceptRegistry.default

        #expect(registry.module(named: "SwiftUI")?.families.contains(.swiftUI) == true)
        #expect(registry.module(named: "Combine")?.families.contains(.stateFlow) == true)
        #expect(registry.module(named: "_Concurrency")?.families.contains(.concurrency) == true)
        #expect(registry.module(named: "SwiftData")?.families.contains(.persistence) == true)
        #expect(registry.module(named: "CoreData")?.families.contains(.persistence) == true)
        #expect(registry.module(named: "StoreKit")?.families.contains(.commerce) == true)
        #expect(registry.module(named: "CloudKit")?.families.contains(.cloud) == true)
        #expect(registry.module(named: "MapKit")?.families.contains(.maps) == true)
        #expect(registry.module(named: "CoreLocation")?.families.contains(.location) == true)
        #expect(registry.module(named: "AVFoundation")?.families.contains(.media) == true)

        #expect(registry.concept(symbolName: "Published")?.moduleName == "Combine")
        #expect(registry.concept(symbolName: "ViewModifier")?.moduleName == "SwiftUI")
        #expect(registry.concept(symbolName: "Observable")?.moduleName == "Observation")
        #expect(registry.concept(symbolName: "Task")?.moduleName == "_Concurrency")
        #expect(registry.concept(symbolName: "Query")?.moduleName == "SwiftData")
        #expect(registry.concept(symbolName: "NSManagedObject")?.moduleName == "CoreData")
        #expect(registry.concept(symbolName: "Product")?.moduleName == "StoreKit")
        #expect(registry.concept(symbolName: "CKRecord")?.moduleName == "CloudKit")
        #expect(registry.concept(symbolName: "Map")?.moduleName == "MapKit")
        #expect(registry.concept(symbolName: "CLLocationManager")?.moduleName == "CoreLocation")
        #expect(registry.concept(symbolName: "AVPlayer")?.moduleName == "AVFoundation")
    }

    @Test
    func moduleImportRolesCarryFrameworkBoosts() throws {
        let registry = AppleSDKConceptRegistry.default

        #expect(registry.moduleImportRoles(for: "SwiftUI").contains(.swiftUI))
        #expect(registry.moduleImportRoles(for: "Combine").contains(.publisherBridge))
        #expect(registry.moduleImportRoles(for: "Observation").contains(.observableModel))
        #expect(registry.moduleImportRoles(for: "_Concurrency").contains(.concurrencyBoundary))
        #expect(registry.moduleImportRoles(for: "SwiftData").contains(.repository))
    }

}
