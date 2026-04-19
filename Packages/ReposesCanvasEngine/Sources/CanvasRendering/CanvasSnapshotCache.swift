import AppKit
import ReposesCanvasModel
import ReposesSemanticStyle
import SwiftUI

@MainActor
public final class CanvasSnapshotCache {
    private enum Constants {
        static let cardSnapshotPadding = CGSize(width: 20, height: 20)
        static let labelSnapshotPadding = CGSize(width: 12, height: 10)
        static let maxTextureCount = 384
    }

    private struct SnapshotCacheKey: Hashable {
        let textureKey: CanvasTextureKey
        let scaleBucket: Int
        let colorScheme: ColorScheme

        init(textureKey: CanvasTextureKey, scale: CGFloat, colorScheme: ColorScheme) {
            self.textureKey = textureKey
            self.scaleBucket = Int((scale * 100).rounded())
            self.colorScheme = colorScheme
        }
    }

    public struct SnapshotTexture {
        public let cgImage: CGImage
        public let logicalSize: CGSize
    }

    private var textures: [SnapshotCacheKey: SnapshotTexture] = [:]
    private var accessOrder: [SnapshotCacheKey: UInt64] = [:]
    private var accessTick: UInt64 = 0

    public init() {}

    var textureCount: Int {
        textures.count
    }

    func texture(for node: CanvasNodeRenderItem, scale: CGFloat, appearance: NSAppearance) -> SnapshotTexture? {
        texture(
            forCardID: node.id,
            worldSize: node.worldRect.size,
            configuration: node.cardConfiguration,
            scale: scale,
            appearance: appearance
        )
    }

    public func texture(
        forCardID id: String,
        worldSize: CGSize,
        configuration: SemanticCardConfiguration,
        scale: CGFloat,
        appearance: NSAppearance
    ) -> SnapshotTexture? {
        let resolvedColorScheme = colorScheme(for: appearance)
        let key = CanvasTextureKey.card(
            CanvasCardTextureKey(
                id: id,
                worldSize: worldSize,
                configuration: configuration
            )
        )
        let cacheKey = SnapshotCacheKey(
            textureKey: key,
            scale: scale,
            colorScheme: resolvedColorScheme
        )

        if let cached = textures[cacheKey] {
            markAccess(for: cacheKey)
            return cached
        }

        let content = SemanticCard(configuration: configuration)
            .environment(\.colorScheme, resolvedColorScheme)
            .padding(.horizontal, Constants.cardSnapshotPadding.width / 2)
            .padding(.vertical, Constants.cardSnapshotPadding.height / 2)

        let renderer = ImageRenderer(content: content)
        renderer.scale = scale
        renderer.proposedSize = ProposedViewSize(width: nil, height: nil)

        guard let cgImage = renderer.cgImage else {
            return nil
        }

        let logicalSize = CGSize(
            width: CGFloat(cgImage.width) / scale,
            height: CGFloat(cgImage.height) / scale
        )
        let texture = SnapshotTexture(cgImage: cgImage, logicalSize: logicalSize)
        textures[cacheKey] = texture
        markAccess(for: cacheKey)
        evictIfNeeded()
        return texture
    }

    func texture(for label: CanvasLabelRenderItem, scale: CGFloat, appearance: NSAppearance) -> SnapshotTexture? {
        let resolvedColorScheme = colorScheme(for: appearance)
        let cacheKey = SnapshotCacheKey(
            textureKey: label.textureKey,
            scale: scale,
            colorScheme: resolvedColorScheme
        )

        if let cached = textures[cacheKey] {
            markAccess(for: cacheKey)
            return cached
        }

        let content = SemanticEdgeLabel(text: label.text, kind: label.kind)
            .environment(\.colorScheme, resolvedColorScheme)
            .padding(.horizontal, Constants.labelSnapshotPadding.width / 2)
            .padding(.vertical, Constants.labelSnapshotPadding.height / 2)
        let renderer = ImageRenderer(content: content)
        renderer.scale = scale

        renderer.proposedSize = ProposedViewSize(
            width: nil,
            height: nil
        )

        guard let cgImage = renderer.cgImage else {
            return nil
        }

        let logicalSize = CGSize(
            width: CGFloat(cgImage.width) / scale,
            height: CGFloat(cgImage.height) / scale
        )
        let texture = SnapshotTexture(cgImage: cgImage, logicalSize: logicalSize)
        textures[cacheKey] = texture
        markAccess(for: cacheKey)
        evictIfNeeded()
        return texture
    }

    public func invalidateAll() {
        textures.removeAll()
        accessOrder.removeAll()
    }

    private func markAccess(for key: SnapshotCacheKey) {
        accessTick &+= 1
        accessOrder[key] = accessTick
    }

    private func evictIfNeeded() {
        guard textures.count > Constants.maxTextureCount else {
            return
        }

        let evictionCount = textures.count - Constants.maxTextureCount
        let keysToEvict = accessOrder
            .sorted { $0.value < $1.value }
            .prefix(evictionCount)
            .map(\.key)

        for key in keysToEvict {
            textures.removeValue(forKey: key)
            accessOrder.removeValue(forKey: key)
        }
    }

    private func colorScheme(for appearance: NSAppearance) -> ColorScheme {
        let match = appearance.bestMatch(from: [.darkAqua, .aqua])
        return match == .darkAqua ? .dark : .light
    }
}
