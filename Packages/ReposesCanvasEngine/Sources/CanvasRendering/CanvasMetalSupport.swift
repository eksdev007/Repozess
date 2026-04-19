import AppKit
import CoreVideo
import Metal
import QuartzCore
import ReposesCanvasModel
import simd

final class CanvasDisplayLinkDriver {
    private var displayLink: CVDisplayLink?
    private let handler: @Sendable () -> Void

    init(handler: @escaping @Sendable () -> Void) {
        self.handler = handler
        var displayLink: CVDisplayLink?
        guard CVDisplayLinkCreateWithActiveCGDisplays(&displayLink) == kCVReturnSuccess else {
            return
        }

        self.displayLink = displayLink

        let callback: CVDisplayLinkOutputCallback = { _, _, _, _, _, context in
            guard let context else {
                return kCVReturnSuccess
            }

            let unmanaged = Unmanaged<CanvasDisplayLinkDriver>.fromOpaque(context)
            let driver = unmanaged.takeUnretainedValue()
            driver.handler()
            return kCVReturnSuccess
        }

        if let displayLink {
            CVDisplayLinkSetOutputCallback(
                displayLink,
                callback,
                Unmanaged.passUnretained(self).toOpaque()
            )
        }
    }

    deinit {
        stop()
    }

    func start() {
        guard let displayLink, CVDisplayLinkIsRunning(displayLink) == false else {
            return
        }

        CVDisplayLinkStart(displayLink)
    }

    func stop() {
        guard let displayLink, CVDisplayLinkIsRunning(displayLink) else {
            return
        }

        CVDisplayLinkStop(displayLink)
    }
}

final class CanvasGridMetalRenderer {
    private struct Uniforms {
        var viewportSize: SIMD2<Float>
        var cameraCenter: SIMD2<Float>
        var zoomScale: Float
        var dotSpacing: Float
        var majorFrequency: Float
        var minorRadius: Float
        var majorRadius: Float
        var backgroundColor: SIMD4<Float>
        var minorColor: SIMD4<Float>
        var majorColor: SIMD4<Float>
    }

    private struct EdgeVertex {
        var position: SIMD2<Float>
        var color: SIMD4<Float>
    }

    private let device: MTLDevice
    private let commandQueue: MTLCommandQueue
    private let pipelineState: MTLRenderPipelineState
    private let edgePipelineState: MTLRenderPipelineState
    private var edgeVertexBuffer: MTLBuffer?
    private var edgeVertexBufferLength = 0

    init?() {
        guard
            let device = MTLCreateSystemDefaultDevice(),
            let commandQueue = device.makeCommandQueue()
        else {
            return nil
        }

        let shaderSource = """
        #include <metal_stdlib>
        using namespace metal;

        struct Uniforms {
            float2 viewportSize;
            float2 cameraCenter;
            float zoomScale;
            float dotSpacing;
            float majorFrequency;
            float minorRadius;
            float majorRadius;
            float4 backgroundColor;
            float4 minorColor;
            float4 majorColor;
        };

        struct Varying {
            float4 position [[position]];
            float2 uv;
        };

        struct EdgeVertexIn {
            float2 position;
            float4 color;
        };

        struct EdgeVarying {
            float4 position [[position]];
            float4 color;
        };

        vertex Varying canvasVertex(uint vertexID [[vertex_id]]) {
            float2 positions[4] = {
                float2(-1.0, 1.0),
                float2(1.0, 1.0),
                float2(-1.0, -1.0),
                float2(1.0, -1.0)
            };

            float2 uvs[4] = {
                float2(0.0, 0.0),
                float2(1.0, 0.0),
                float2(0.0, 1.0),
                float2(1.0, 1.0)
            };

            Varying out;
            out.position = float4(positions[vertexID], 0.0, 1.0);
            out.uv = uvs[vertexID];
            return out;
        }

        fragment float4 canvasFragment(Varying in [[stage_in]], constant Uniforms &uniforms [[buffer(0)]]) {
            float2 screenPoint = in.uv * uniforms.viewportSize;
            float2 worldPoint = uniforms.cameraCenter + ((screenPoint - (uniforms.viewportSize / 2.0)) / uniforms.zoomScale);

            float2 gridPoint = worldPoint / uniforms.dotSpacing;
            float2 nearestGrid = round(gridPoint);
            float2 worldDelta = abs(gridPoint - nearestGrid) * uniforms.dotSpacing;
            float distance = length(worldDelta * uniforms.zoomScale);

            bool major = fmod(abs(nearestGrid.x), uniforms.majorFrequency) < 0.001 &&
                         fmod(abs(nearestGrid.y), uniforms.majorFrequency) < 0.001;

            float radius = (major ? uniforms.majorRadius : uniforms.minorRadius) * uniforms.zoomScale;
            float alpha = 1.0 - smoothstep(radius, radius + 1.0, distance);
            float4 dotColor = major ? uniforms.majorColor : uniforms.minorColor;
            float visibility = dotColor.a;
            return mix(uniforms.backgroundColor, dotColor, alpha * visibility);
        }

        vertex EdgeVarying edgeVertex(
            const device EdgeVertexIn *vertices [[buffer(0)]],
            constant Uniforms &uniforms [[buffer(1)]],
            uint vertexID [[vertex_id]]
        ) {
            EdgeVertexIn in = vertices[vertexID];
            float2 normalized = float2(
                (in.position.x / uniforms.viewportSize.x) * 2.0 - 1.0,
                1.0 - (in.position.y / uniforms.viewportSize.y) * 2.0
            );

            EdgeVarying out;
            out.position = float4(normalized, 0.0, 1.0);
            out.color = in.color;
            return out;
        }

        fragment float4 edgeFragment(EdgeVarying in [[stage_in]]) {
            return in.color;
        }
        """

        let library: MTLLibrary
        do {
            library = try device.makeLibrary(source: shaderSource, options: nil)
        } catch {
            Self.reportRendererFailure("compile grid shader library", error: error)
            return nil
        }

        guard let vertexFunction = library.makeFunction(name: "canvasVertex"),
              let fragmentFunction = library.makeFunction(name: "canvasFragment"),
              let edgeVertexFunction = library.makeFunction(name: "edgeVertex"),
              let edgeFragmentFunction = library.makeFunction(name: "edgeFragment")
        else {
            Self.reportRendererFailure("resolve grid shader functions", error: nil)
            return nil
        }

        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = vertexFunction
        descriptor.fragmentFunction = fragmentFunction
        descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm

        let pipelineState: MTLRenderPipelineState
        do {
            pipelineState = try device.makeRenderPipelineState(descriptor: descriptor)
        } catch {
            Self.reportRendererFailure("create grid render pipeline", error: error)
            return nil
        }

        let edgeDescriptor = MTLRenderPipelineDescriptor()
        edgeDescriptor.vertexFunction = edgeVertexFunction
        edgeDescriptor.fragmentFunction = edgeFragmentFunction
        edgeDescriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
        edgeDescriptor.colorAttachments[0].isBlendingEnabled = true
        edgeDescriptor.colorAttachments[0].rgbBlendOperation = .add
        edgeDescriptor.colorAttachments[0].alphaBlendOperation = .add
        edgeDescriptor.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
        edgeDescriptor.colorAttachments[0].sourceAlphaBlendFactor = .one
        edgeDescriptor.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
        edgeDescriptor.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha

        let edgePipelineState: MTLRenderPipelineState
        do {
            edgePipelineState = try device.makeRenderPipelineState(descriptor: edgeDescriptor)
        } catch {
            Self.reportRendererFailure("create edge render pipeline", error: error)
            return nil
        }

        self.device = device
        self.commandQueue = commandQueue
        self.pipelineState = pipelineState
        self.edgePipelineState = edgePipelineState
    }

    var metalDevice: MTLDevice {
        device
    }

    private static func reportRendererFailure(_ operation: String, error: Error?) {
        let details = error.map { ": \($0)" } ?? ""
        FileHandle.standardError.write(Data("Reposes canvas Metal renderer failed to \(operation)\(details)\n".utf8))
    }

    func draw(
        on metalLayer: CAMetalLayer,
        camera: CanvasCamera,
        appearance _: NSAppearance,
        style: CanvasGridStyle,
        edgeSegments: [CanvasMetalEdgeSegment] = []
    ) {
        guard
            camera.viewportSize.width > 0,
            camera.viewportSize.height > 0,
            let drawable = metalLayer.nextDrawable(),
            let commandBuffer = commandQueue.makeCommandBuffer()
        else {
            return
        }

        let renderPassDescriptor = MTLRenderPassDescriptor()
        renderPassDescriptor.colorAttachments[0].texture = drawable.texture
        renderPassDescriptor.colorAttachments[0].loadAction = .clear
        renderPassDescriptor.colorAttachments[0].storeAction = .store
        renderPassDescriptor.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0)

        guard let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: renderPassDescriptor) else {
            return
        }

        let background = NSColor.clear
        let minorOpacity = style.isVisible ? style.minorOpacity : 0
        let majorOpacity = style.isVisible ? style.majorOpacity : 0
        let minor = (NSColor.separatorColor.withAlphaComponent(minorOpacity).usingColorSpace(.deviceRGB) ?? .separatorColor)
        let major = (NSColor.separatorColor.withAlphaComponent(majorOpacity).usingColorSpace(.deviceRGB) ?? .separatorColor)

        var uniforms = Uniforms(
            viewportSize: SIMD2(Float(camera.viewportSize.width), Float(camera.viewportSize.height)),
            cameraCenter: SIMD2(Float(camera.center.x), Float(camera.center.y)),
            zoomScale: Float(camera.zoomScale),
            dotSpacing: Float(style.spacing),
            majorFrequency: 4,
            minorRadius: 1,
            majorRadius: 1.5,
            backgroundColor: background.simdRGBA,
            minorColor: minor.simdRGBA,
            majorColor: major.simdRGBA
        )

        encoder.setRenderPipelineState(pipelineState)
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 0)
        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)

        drawEdges(edgeSegments, uniforms: &uniforms, encoder: encoder)
        encoder.endEncoding()

        commandBuffer.present(drawable)
        commandBuffer.commit()
    }

    private func drawEdges(
        _ edgeSegments: [CanvasMetalEdgeSegment],
        uniforms: inout Uniforms,
        encoder: MTLRenderCommandEncoder
    ) {
        guard edgeSegments.isEmpty == false else {
            return
        }

        let vertices = edgeSegments.flatMap(edgeVertices(for:))
        guard vertices.isEmpty == false else {
            return
        }

        guard let vertexBuffer = edgeVertexBuffer(containing: vertices) else {
            return
        }

        encoder.setRenderPipelineState(edgePipelineState)
        encoder.setVertexBuffer(vertexBuffer, offset: 0, index: 0)
        encoder.setVertexBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 1)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: vertices.count)
    }

    private func edgeVertexBuffer(containing vertices: [EdgeVertex]) -> MTLBuffer? {
        let length = MemoryLayout<EdgeVertex>.stride * vertices.count
        if edgeVertexBufferLength < length {
            edgeVertexBuffer = device.makeBuffer(length: length, options: .storageModeShared)
            edgeVertexBufferLength = edgeVertexBuffer?.length ?? 0
        }

        guard let edgeVertexBuffer else {
            return nil
        }

        vertices.withUnsafeBytes { bytes in
            edgeVertexBuffer.contents().copyMemory(from: bytes.baseAddress!, byteCount: length)
        }
        return edgeVertexBuffer
    }

    private func edgeVertices(for segment: CanvasMetalEdgeSegment) -> [EdgeVertex] {
        let dx = segment.end.x - segment.start.x
        let dy = segment.end.y - segment.start.y
        let length = hypot(dx, dy)
        guard length > 0.001, segment.width > 0.001, segment.color.w > 0 else {
            return []
        }

        let normal = SIMD2<Float>(Float(-dy / length), Float(dx / length)) * Float(segment.width / 2)
        let start = SIMD2(Float(segment.start.x), Float(segment.start.y))
        let end = SIMD2(Float(segment.end.x), Float(segment.end.y))
        let color = segment.color

        return [
            EdgeVertex(position: start + normal, color: color),
            EdgeVertex(position: start - normal, color: color),
            EdgeVertex(position: end + normal, color: color),
            EdgeVertex(position: end + normal, color: color),
            EdgeVertex(position: start - normal, color: color),
            EdgeVertex(position: end - normal, color: color),
        ]
    }
}

private extension NSColor {
    var simdRGBA: SIMD4<Float> {
        let rgb = usingColorSpace(.deviceRGB) ?? self
        return SIMD4(
            Float(rgb.redComponent),
            Float(rgb.greenComponent),
            Float(rgb.blueComponent),
            Float(rgb.alphaComponent)
        )
    }
}

struct CanvasMetalEdgeSegment: Equatable {
    let start: CGPoint
    let end: CGPoint
    let width: CGFloat
    let color: SIMD4<Float>
}
