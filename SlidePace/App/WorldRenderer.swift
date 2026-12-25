import UIKit
import MetalKit
import ImageIO

/// One world: a picture, two small maps of what moves in it, and the numbers for the shader.
/// (Resources/Worlds: worlds.json and world.shader; the maps are made by tools/worlds.)
struct WorldScene: Equatable {
    var id: String
    var image: URL
    /// Depth, water and clouds, lights.
    var map1: URL?
    /// Which way things flow, and what sways in the wind.
    var map2: URL?
    /// The sails of a mill.
    var sprite: URL? = nil
    var values: [String: [Float]] = [:]
    /// More things in the air: each layer changes a few of the values.
    var layers: [[String: [Float]]] = []

    /// How far the camera wanders.
    var move: Float { values["move"]?.first ?? 0.010 }

    static func numbers(_ d: [String: Any]) -> [String: [Float]] {
        var out: [String: [Float]] = [:]
        for (k, v) in d {
            if let n = v as? NSNumber { out[k] = [n.floatValue] } else if let l = v as? [NSNumber] { out[k] = l.map(\.floatValue) }
        }
        return out
    }
}

/// The values the shader reads. Where each one lies in memory is worked out from the shader's own `struct U`, so the two cannot disagree.
struct WorldUniforms {
    struct Field: Equatable { var offset: Int; var count: Int }
    private(set) var bytes: [UInt8]
    let fields: [String: Field]

    init(source: String) {
        var fields: [String: Field] = [:]
        var at = 0
        if let a = source.range(of: "struct U {"), let b = source.range(of: "};", range: a.upperBound..<source.endIndex) {
            let body = source[a.upperBound..<b.lowerBound].split(separator: "\n").map { $0.components(separatedBy: "//")[0] }.joined(separator: " ")
            for statement in body.split(separator: ";") {
                let words = statement.split(whereSeparator: { $0 == " " || $0 == "," || $0 == "\t" })
                guard let type = words.first, let n = ["float": 1, "vec2": 2, "vec3": 3][String(type)] else { continue }
                let (size, align) = n == 1 ? (4, 4) : n == 2 ? (8, 8) : (16, 16)
                for name in words.dropFirst() {
                    at = (at + align - 1) / align * align
                    fields[String(name)] = Field(offset: at, count: n)
                    at += size
                }
            }
        }
        self.fields = fields
        bytes = [UInt8](repeating: 0, count: (at + 15) / 16 * 16)
    }

    mutating func set(_ name: String, _ value: [Float]) {
        guard let f = fields[name] else { return }
        for (i, v) in value.prefix(f.count).enumerated() {
            withUnsafeBytes(of: v) { raw in for k in 0..<4 { bytes[f.offset + i * 4 + k] = raw[k] } }
        }
    }
    mutating func set(_ name: String, _ value: Float) { set(name, [value]) }
    mutating func set(_ values: [String: [Float]]) { for (k, v) in values { set(k, v) } }

    func value(_ name: String) -> [Float] {
        guard let f = fields[name] else { return [] }
        return (0..<f.count).map { i in bytes[(f.offset + i * 4)..<(f.offset + i * 4 + 4)].withUnsafeBytes { $0.loadUnaligned(as: Float.self) } }
    }
}

/// Draws a world with Metal: the picture first, then everything in the air.
final class WorldRenderer: @unchecked Sendable {
    let device: MTLDevice
    let queue: MTLCommandQueue
    let layout: WorldUniforms
    private let world: MTLRenderPipelineState
    private let air: MTLRenderPipelineState
    private let noise: MTLTexture
    private let nothing: MTLTexture
    static let format = MTLPixelFormat.bgra8Unorm

    /// A world whose pictures are on the graphics chip.
    struct Loaded: @unchecked Sendable {
        var scene: WorldScene
        var image: MTLTexture
        var map1: MTLTexture
        var map2: MTLTexture
        var sprite: MTLTexture
        var bytes: Int { image.allocatedSize + map1.allocatedSize + map2.allocatedSize + sprite.allocatedSize }
    }

    /// What changes from frame to frame.
    struct Moment {
        var time: Float = 9
        var growth: Float = 0.75
        var shade: Float = 1
        var beat: Float = 99
        var beatGain: Float = 1
        /// Calm, normal or epic: how far the camera wanders and how much is in the air.
        var power: Float = 1
    }

    /// The shader is compiled on the iPad the first time (the system keeps the result), away from the main thread.
    static func make(source: String) async throws -> WorldRenderer {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else { throw Failure.noMetal }
        let text = head + source.replacingOccurrences(of: "const float PI", with: "constant float PI") + tail
        let library: MTLLibrary = try await within(20) { done in device.makeLibrary(source: text, options: nil) { l, e in done(l, e) } }
        let a = MTLRenderPipelineDescriptor()
        a.vertexFunction = library.makeFunction(name: "worldVertex")
        a.fragmentFunction = library.makeFunction(name: "worldFragment")
        a.colorAttachments[0].pixelFormat = format
        let b = MTLRenderPipelineDescriptor()
        b.vertexFunction = library.makeFunction(name: "airVertex")
        b.fragmentFunction = library.makeFunction(name: "airFragment")
        let c = b.colorAttachments[0]!
        c.pixelFormat = format
        c.isBlendingEnabled = true
        c.sourceRGBBlendFactor = .one
        c.destinationRGBBlendFactor = .oneMinusSourceAlpha
        c.sourceAlphaBlendFactor = .one
        c.destinationAlphaBlendFactor = .oneMinusSourceAlpha
        let one: MTLRenderPipelineState = try await within(20) { done in device.makeRenderPipelineState(descriptor: a) { s, e in done(s, e) } }
        let two: MTLRenderPipelineState = try await within(20) { done in device.makeRenderPipelineState(descriptor: b) { s, e in done(s, e) } }
        return try WorldRenderer(device: device, queue: queue, source: source, world: one, air: two)
    }

    /// The system's compiler works in a process of its own, which can hang. Nothing here waits for it for ever.
    private static func within<T>(_ seconds: Double, _ start: (@escaping (T?, Error?) -> Void) -> Void) async throws -> T {
        let once = Once()
        return try await withCheckedThrowingContinuation { (c: CheckedContinuation<T, Error>) in
            start { value, error in
                guard once.first() else { return }
                if let value { c.resume(returning: value) } else { c.resume(throwing: error ?? Failure.noMetal) }
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + seconds) { if once.first() { c.resume(throwing: Failure.slow) } }
        }
    }

    enum Failure: Error { case noMetal, noTexture, slow }

    private init(device: MTLDevice, queue: MTLCommandQueue, source: String, world: MTLRenderPipelineState, air: MTLRenderPipelineState) throws {
        self.device = device
        self.queue = queue
        self.world = world
        self.air = air
        layout = WorldUniforms(source: source)
        noise = try WorldRenderer.texture(device, size: 256, bytes: WorldRenderer.randomBytes())
        // no depth, nothing moves
        nothing = try WorldRenderer.texture(device, size: 1, bytes: [0, 0, 0, 255])
    }

    /// The same numbers as in tools/worlds/preview.html.
    static func randomBytes() -> [UInt8] {
        var s: UInt32 = 1_234_567
        return (0..<256 * 256 * 4).map { _ in
            s = (s &* 1_103_515_245 &+ 12345) & 0x7fff_ffff
            return UInt8((s >> 16) & 255)
        }
    }

    private static func texture(_ device: MTLDevice, size: Int, bytes: [UInt8]) throws -> MTLTexture {
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: size, height: size, mipmapped: false)
        d.usage = .shaderRead
        guard let t = device.makeTexture(descriptor: d) else { throw Failure.noTexture }
        t.replace(region: MTLRegionMake2D(0, 0, size, size), mipmapLevel: 0, withBytes: bytes, bytesPerRow: size * 4)
        return t
    }

    func load(_ s: WorldScene) async throws -> Loaded {
        func one(_ u: URL, mips: Bool) async throws -> MTLTexture { try await picture(u, mips: mips) }
        let image = try await one(s.image, mips: true)
        var m1 = nothing, m2 = nothing, sprite = nothing
        if let u = s.map1 { m1 = try await one(u, mips: false) }
        if let u = s.map2 { m2 = try await one(u, mips: false) }
        if let u = s.sprite { sprite = try await one(u, mips: true) }
        return Loaded(scene: s, image: image, map1: m1, map2: m2, sprite: sprite)
    }

    /// Work for the graphics chip is prepared here, one piece after the other, away from the screen.
    private static let desk = DispatchQueue(label: "slidepace.world", qos: .userInitiated)
    private final class Once {
        private let lock = NSLock()
        private var done = false
        func first() -> Bool { lock.lock(); defer { lock.unlock() }; if done { return false }; done = true; return true }
    }

    /// Does something on the graphics chip and waits until it is done, but never for ever. Everything it needed is let go straight away.
    private func run(_ work: @escaping (MTLCommandBuffer) throws -> Void) async throws {
        try await withCheckedThrowingContinuation { (done: CheckedContinuation<Void, Error>) in
            WorldRenderer.desk.async { [queue] in
                autoreleasepool {
                    let once = Once()
                    do {
                        guard let b = queue.makeCommandBuffer() else { throw Failure.noTexture }
                        try work(b)
                        b.addCompletedHandler { b in
                            guard once.first() else { return }
                            if b.status == .completed { done.resume() } else { done.resume(throwing: Failure.noTexture) }
                        }
                        b.commit()
                        DispatchQueue.global().asyncAfter(deadline: .now() + 12) { if once.first() { done.resume(throwing: Failure.noTexture) } }
                    } catch {
                        if once.first() { done.resume(throwing: error) }
                    }
                }
            }
        }
    }

    /// Any kind of picture file, as plain numbers on the graphics chip (kept there in its own packed form, which is cheapest to read).
    private func picture(_ u: URL, mips: Bool) async throws -> MTLTexture {
        let device = device
        var made: MTLTexture?
        try await run { buffer in
            guard let source = CGImageSourceCreateWithURL(u as CFURL, nil), let i = CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCache: false] as CFDictionary),
                  let space = CGColorSpace(name: CGColorSpace.sRGB) else { throw Failure.noTexture }
            let w = i.width, h = i.height, row = (w * 4 + 255) / 256 * 256
            guard let numbers = device.makeBuffer(length: row * h, options: .storageModeShared),
                  let c = CGContext(data: numbers.contents(), width: w, height: h, bitsPerComponent: 8, bytesPerRow: row, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { throw Failure.noTexture }
            c.interpolationQuality = .none
            c.setBlendMode(.copy)
            c.draw(i, in: CGRect(x: 0, y: 0, width: w, height: h))
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: w, height: h, mipmapped: mips)
            d.usage = .shaderRead
            d.storageMode = .private
            guard let t = device.makeTexture(descriptor: d), let e = buffer.makeBlitCommandEncoder() else { throw Failure.noTexture }
            e.copy(from: numbers, sourceOffset: 0, sourceBytesPerRow: row, sourceBytesPerImage: row * h, sourceSize: MTLSize(width: w, height: h, depth: 1), to: t, destinationSlice: 0, destinationLevel: 0, destinationOrigin: MTLOrigin())
            if mips { e.generateMipmaps(for: t) }
            e.endEncoding()
            made = t
        }
        guard let made else { throw Failure.noTexture }
        return made
    }

    func uniforms(_ l: Loaded, _ m: Moment, size: CGSize) -> WorldUniforms {
        var u = layout
        u.set(WorldRenderer.defaults)
        u.set(l.scene.values)
        let wander = l.scene.move * (0.4 + 0.6 * m.power)
        u.set("size", [Float(size.width), Float(size.height)])
        u.set("image", [Float(l.image.width), Float(l.image.height)])
        u.set("drift", [sin(m.time * 0.17) * wander, sin(m.time * 0.13 + 1) * wander * 0.55])
        u.set("time", m.time)
        u.set("growth", m.growth)
        u.set("shade", (l.scene.values["shade"]?.first ?? 1) * m.shade)
        u.set("beat", m.beat)
        u.set("beatGain", m.beatGain)
        return u
    }

    func draw(_ l: Loaded, _ m: Moment, size: CGSize, pass: MTLRenderPassDescriptor, into buffer: MTLCommandBuffer) {
        guard size.width > 1, size.height > 1, let e = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }
        let base = uniforms(l, m, size: size)
        for (i, t) in [l.image, l.map1, l.map2, noise, l.sprite].enumerated() {
            e.setFragmentTexture(t, index: i)
            e.setVertexTexture(t, index: i)
        }
        func put(_ u: WorldUniforms) {
            e.setVertexBytes(u.bytes, length: u.bytes.count, index: 0)
            e.setFragmentBytes(u.bytes, length: u.bytes.count, index: 0)
        }
        put(base)
        e.setRenderPipelineState(world)
        e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        for layer in [[:]] + l.scene.layers {
            var u = base
            u.set(layer)
            let count = Int((u.value("count").first ?? 0) * (0.45 + 0.55 * m.power))
            guard (u.value("kind").first ?? 0) > 0, count > 0 else { continue }
            put(u)
            e.setRenderPipelineState(air)
            e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6, instanceCount: count)
        }
        e.endEncoding()
    }

    /// One frame as a picture, for the quiet screens.
    func still(_ l: Loaded, _ m: Moment, width: Int, height: Int) async -> UIImage? {
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: WorldRenderer.format, width: width, height: height, mipmapped: false)
        d.usage = [.renderTarget, .shaderRead]
        d.storageMode = .shared
        guard let t = device.makeTexture(descriptor: d) else { return nil }
        do {
            try await run { [self] buffer in
                let pass = MTLRenderPassDescriptor()
                pass.colorAttachments[0].texture = t
                pass.colorAttachments[0].loadAction = .clear
                pass.colorAttachments[0].storeAction = .store
                draw(l, m, size: CGSize(width: width, height: height), pass: pass, into: buffer)
            }
        } catch { return nil }
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        t.getBytes(&bytes, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        let info = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.noneSkipFirst.rawValue
        guard let p = CGDataProvider(data: Data(bytes) as CFData), let space = CGColorSpace(name: CGColorSpace.sRGB),
              let cg = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4, space: space,
                               bitmapInfo: CGBitmapInfo(rawValue: info), provider: p, decode: nil, shouldInterpolate: true, intent: .defaultIntent) else { return nil }
        return UIImage(cgImage: cg)
    }

    /// What a world has when its numbers say nothing (the same as DEFAULT in tools/worlds/render.py).
    static let defaults: [String: [Float]] = [
        "focus": [0.5, 0.5], "zoom": [1.05], "pivot": [0.35], "flowPeriod": [6], "rippleSize": [1], "horizon": [0.5], "twinkleGrid": [26], "twinkleSpeed": [1], "glowWave": [1],
        "starScale": [34], "starSky": [0.055], "curtainY": [0.45], "fogScale": [2], "fogSpeed": [0.02], "fogNear": [0.2], "fogFar": [0.9], "fogHigh": [1], "fogColor": [0.7, 0.75, 0.8],
        "raysReach": [0.7], "raysSpeed": [0.05], "raysFrom": [0.5, 0], "raysColor": [1, 0.95, 0.8], "breatheAt": [0.5, 0.5], "breatheSize": [0.1],
        "exposure": [1], "contrast": [1], "saturation": [1], "vignette": [0.35], "shade": [1], "partSize": [1], "partSpeed": [1], "wind": [1],
        "partColor": [1, 1, 1], "partColor2": [1, 1, 1], "partSpread": [0.02],
    ]

    // MARK: The few lines that make the shared shader a Metal one

    private static let head = """
    #include <metal_stdlib>
    using namespace metal;
    #define vec2 float2
    #define vec3 float3
    #define vec4 float4
    #define constant_ constant
    #define U_ U&
    #define Part_ Part
    constexpr sampler s_img(filter::linear, mip_filter::linear, address::clamp_to_edge);
    constexpr sampler s_m1(filter::linear, address::clamp_to_edge);
    constexpr sampler s_m2(filter::linear, address::clamp_to_edge);
    constexpr sampler s_noi(filter::linear, address::repeat);
    constexpr sampler s_spr(filter::linear, mip_filter::linear, address::clamp_to_edge);
    #define TEXL(t, uv, l) t.sample(s_##t, uv, level(l))
    #define T_ARGS , texture2d<float> img, texture2d<float> m1, texture2d<float> m2, texture2d<float> noi, texture2d<float> spr, constant U& u
    #define T_PASS , img, m1, m2, noi, spr, u

    """

    private static let tail = """

    struct WorldV { float4 pos [[position]]; float2 p; };
    vertex WorldV worldVertex(uint i [[vertex_id]]) {
        float2 q = float2(i == 1 ? 3.0 : -1.0, i == 2 ? 3.0 : -1.0);
        WorldV o;
        o.pos = float4(q, 0.0, 1.0);
        o.p = float2(q.x * 0.5 + 0.5, 0.5 - q.y * 0.5);
        return o;
    }
    fragment float4 worldFragment(WorldV v [[stage_in]], constant U& u [[buffer(0)]], texture2d<float> img [[texture(0)]], texture2d<float> m1 [[texture(1)]],
                                  texture2d<float> m2 [[texture(2)]], texture2d<float> noi [[texture(3)]], texture2d<float> spr [[texture(4)]]) {
        return float4(worldColor(v.p, img, m1, m2, noi, spr, u), 1.0);
    }

    struct AirV { float4 pos [[position]]; float2 q; float2 at; float4 a [[flat]]; };
    vertex AirV airVertex(uint c [[vertex_id]], uint i [[instance_id]], constant U& u [[buffer(0)]]) {
        float2 q = float2((c == 1 || c == 2 || c == 4) ? 1.0 : -1.0, (c == 2 || c == 4 || c == 5) ? 1.0 : -1.0);
        Part p = partAt(int(i), u);
        float2 at = p.at + q.x * p.axisX + q.y * p.axisY;
        AirV o;
        o.pos = float4(at.x * 2.0 - 1.0, 1.0 - at.y * 2.0, 0.0, 1.0);
        o.q = q;
        o.at = at;
        o.a = float4(p.depth, p.alpha, p.seed, p.turn);
        return o;
    }
    fragment float4 airFragment(AirV v [[stage_in]], constant U& u [[buffer(0)]], texture2d<float> m1 [[texture(1)]]) {
        Part p;
        p.at = v.at; p.axisX = float2(0.0); p.axisY = float2(0.0);
        p.depth = v.a.x; p.alpha = v.a.y; p.seed = v.a.z; p.turn = v.a.w;
        return partColor(v.q, p, m1.sample(s_m1, cover(v.at, u), level(0.0)).xyz, u);
    }
    """
}
