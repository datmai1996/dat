// SPDX-License-Identifier: GPL-3.0-only
//
//  AnimatedImageView.swift
//  Smooth, memory-safe animated previews (GIF / APNG / WebP) for grids.
//
//  Instead of decoding every frame up front (a 180-frame wallpaper GIF would
//  take ~160 MB), frames are streamed: only the compressed file and the frame
//  on screen live in memory, the next frame is decoded on a background queue,
//  and playback pauses whenever the cell leaves the screen.
//

import SwiftUI
import UIKit
import ImageIO

struct AnimatedImageView: UIViewRepresentable {
    @Environment(\.scenePhase) private var scenePhase
    let url: URL?
    var animate: Bool = true
    var contentMode: UIView.ContentMode = .scaleAspectFill
    /// Longest edge of a decoded frame, in pixels. Sources smaller than this
    /// are decoded at their native size.
    var maxPixelSize: Int = 720

    // Keep the same initializer available to existing callers.
    init(url: URL?, animate: Bool = true, contentMode: UIView.ContentMode = .scaleAspectFill, maxPixelSize: Int = 720) {
        self.url = url
        self.animate = animate
        self.contentMode = contentMode
        self.maxPixelSize = maxPixelSize
    }

    func makeUIView(context: Context) -> AnimatedFrameView {
        let view = AnimatedFrameView()
        view.contentMode = contentMode
        view.clipsToBounds = true
        view.backgroundColor = .clear
        return view
    }

    func updateUIView(_ uiView: AnimatedFrameView, context: Context) {
        uiView.contentMode = contentMode
        if scenePhase != .active { uiView.sceneActive = false }
        uiView.load(url: url, animate: animate, maxPixelSize: maxPixelSize)
        if scenePhase == .active { uiView.sceneActive = true }
    }

    static func dismantleUIView(_ uiView: AnimatedFrameView, coordinator: ()) {
        uiView.reset()
    }
}

// MARK: - View

/// Never reports an intrinsic size, so SwiftUI sizes it from the layout (a
/// fixed-aspect card) instead of the image's pixel size.
final class AnimatedFrameView: UIImageView {
    private var key: String?
    private var loadID = UUID()
    private var task: URLSessionDataTask?
    private var player: FramePlayer?
    var sceneActive = false {
        didSet { if oldValue != sceneActive { updatePlayback() } }
    }

    private func updatePlayback() {
        let center = NotificationCenter.default
        center.removeObserver(self, name: .NSProcessInfoPowerStateDidChange, object: nil)
        guard sceneActive, window != nil, let player else {
            player?.stop()
            return
        }
        center.addObserver(self, selector: #selector(powerChanged(_:)),
                           name: .NSProcessInfoPowerStateDidChange, object: nil)
        player.start()
    }

    @objc nonisolated private func powerChanged(_ notification: Notification) {
        Task { @MainActor [weak self] in self?.player?.adjustRate() }
    }

    override var intrinsicContentSize: CGSize {
        CGSize(width: UIView.noIntrinsicMetric, height: UIView.noIntrinsicMetric)
    }

    func load(url: URL?, animate: Bool, maxPixelSize: Int) {
        let newKey = url.map { "\($0.absoluteString)|\(animate)|\(maxPixelSize)" }
        guard newKey != key else { return }
        reset()
        key = newKey
        guard let url else { return }
        // A reused cell may load A, B, then A before the first decode returns.
        let requestID = loadID

        if let data = PreviewDataCache.shared.data(for: url) {
            configure(with: data, animate: animate, maxPixelSize: maxPixelSize, requestID: requestID)
            return
        }
        let request = URLRequest(url: url, cachePolicy: .returnCacheDataElseLoad, timeoutInterval: 30)
        task = URLSession.shared.dataTask(with: request) { [weak self] data, response, _ in
            guard let data, !data.isEmpty else { return }
            if let http = response as? HTTPURLResponse, !(200..<300 ~= http.statusCode) { return }
            PreviewDataCache.shared.store(data, for: url)
            Task { @MainActor in
                guard let self, self.loadID == requestID else { return }
                self.configure(with: data, animate: animate, maxPixelSize: maxPixelSize, requestID: requestID)
            }
        }
        task?.resume()
    }

    private func configure(with data: Data, animate: Bool, maxPixelSize: Int, requestID: UUID) {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let player = FramePlayer(data: data, maxPixelSize: maxPixelSize, animated: animate)
            let first = player?.frame(at: 0)
            Task { @MainActor in
                guard let self, self.loadID == requestID else { return }
                self.image = first
                guard animate, let player, player.isAnimated else { return }
                player.onFrame = { [weak self] frame in self?.image = frame }
                self.player = player
                self.updatePlayback()
            }
        }
    }

    func reset() {
        loadID = UUID()
        NotificationCenter.default.removeObserver(self, name: .NSProcessInfoPowerStateDidChange, object: nil)
        task?.cancel()
        task = nil
        player?.stop()
        player = nil
        key = nil
        image = nil
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        updatePlayback()
    }
}

// MARK: - Frame player

/// Streams frames from a CGImageSource, timed by a display link.
final class FramePlayer: @unchecked Sendable {
    private let source: CGImageSource
    private let delays: [Double]
    private let canReduceRate: Bool
    private let frameCount: Int
    private let maxPixelSize: Int
    private let needsDownscale: Bool
    private let queue = DispatchQueue(label: "samae.preview.decode", qos: .userInitiated)

    var onFrame: (@MainActor @Sendable (UIImage) -> Void)?
    private var link: CADisplayLink?
    private var index = 0
    private var elapsed: CFTimeInterval = 0
    private var lastTimestamp: CFTimeInterval = 0
    private var decoding = false
    private var playbackID: UInt64 = 0

    var isAnimated: Bool { frameCount > 1 }

    init?(data: Data, maxPixelSize: Int, animated: Bool = true) {
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary) else {
            return nil
        }
        // When only the poster is needed, let the first-frame decode validate it.
        let count = animated ? CGImageSourceGetCount(source) : 1
        guard count > 0 else { return nil }
        self.source = source
        self.frameCount = count
        self.maxPixelSize = maxPixelSize
        var delays: [Double] = []
        delays.reserveCapacity(count)
        var allFramesSlow = count > 1
        if count > 1 {
            for i in 0..<count {
                let duration = Self.frameDuration(source, i)
                // A missing or very short delay can use the playback fallback,
                // but is not evidence that the source qualifies for 15 Hz.
                if let duration, duration.isFinite, duration >= 0.1 {
                    delays.append(duration)
                } else {
                    allFramesSlow = false
                    delays.append(Self.clamp(duration))
                }
            }
        }
        self.delays = delays
        self.canReduceRate = allFramesSlow
        if let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
           let w = props[kCGImagePropertyPixelWidth] as? Int,
           let h = props[kCGImagePropertyPixelHeight] as? Int {
            needsDownscale = max(w, h) > maxPixelSize
        } else {
            needsDownscale = true
        }
    }

    deinit {
        // A display link must be invalidated on the thread it runs on (main).
        if let link {
            if Thread.isMainThread { link.invalidate() }
            else { DispatchQueue.main.async { link.invalidate() } }
        }
    }

    /// Decodes one fully composited frame (ImageIO handles GIF disposal).
    func frame(at index: Int) -> UIImage? {
        let cg: CGImage?
        if needsDownscale {
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceShouldCacheImmediately: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            ]
            cg = CGImageSourceCreateThumbnailAtIndex(source, index, options as CFDictionary)
        } else {
            cg = CGImageSourceCreateImageAtIndex(source, index, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
        }
        return cg.map { UIImage(cgImage: $0) }
    }

    func start() {
        guard isAnimated, link == nil else { return }
        lastTimestamp = 0
        let link = CADisplayLink(target: DisplayLinkProxy(self), selector: #selector(DisplayLinkProxy.tick(_:)))
        self.link = link
        adjustRate()
        link.add(to: .main, forMode: .common)
    }

    func adjustRate() {
        // Keep elapsed time and the existing link across power changes.
        guard let link else { return }
        let hz: Float
        if ProcessInfo.processInfo.isLowPowerModeEnabled && canReduceRate {
            hz = 15
        } else {
            hz = 30
        }
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 10, maximum: hz, preferred: hz)
    }

    func stop() {
        guard let link else { return }
        playbackID &+= 1
        link.invalidate()
        self.link = nil
    }

    fileprivate func tick(_ link: CADisplayLink) {
        guard self.link === link, isAnimated else { return }
        let now = link.timestamp
        guard lastTimestamp != 0 else { lastTimestamp = now; return }
        elapsed += now - lastTimestamp
        lastTimestamp = now
        guard !decoding, elapsed + 1e-9 >= delays[index] else { return }
        // Decode only the frame due at this timestamp. Multiple source frames
        // can fit in a single display interval, even at 30 Hz.
        var remaining = max(0, elapsed - delays[index])
        if remaining > 0.5 { remaining = 0 } // avoid a burst after a stall
        var due = (index + 1) % frameCount
        while remaining + 1e-9 >= delays[due] { // delays are at least 11 ms
            remaining = max(0, remaining - delays[due])
            due = (due + 1) % frameCount
        }
        guard due != index else {
            elapsed = remaining
            return
        }
        let consumed = elapsed - remaining
        let next = due
        let session = playbackID
        decoding = true
        queue.async { [weak self] in
            guard let self else { return }
            let image = self.frame(at: next)
            Task { @MainActor in
                self.decoding = false
                guard self.playbackID == session, self.link != nil else { return }
                self.elapsed -= consumed
                self.index = next
                if let image { self.onFrame?(image) }
            }
        }
    }

    private static func frameDuration(_ source: CGImageSource, _ index: Int) -> Double? {
        guard let props = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any] else { return nil }
        if let gif = props[kCGImagePropertyGIFDictionary] as? [CFString: Any] {
            return (gif[kCGImagePropertyGIFUnclampedDelayTime] as? Double) ?? (gif[kCGImagePropertyGIFDelayTime] as? Double)
        }
        if let png = props[kCGImagePropertyPNGDictionary] as? [CFString: Any] {
            return (png[kCGImagePropertyAPNGUnclampedDelayTime] as? Double) ?? (png[kCGImagePropertyAPNGDelayTime] as? Double)
        }
        if let webp = props[kCGImagePropertyWebPDictionary] as? [CFString: Any] {
            return (webp[kCGImagePropertyWebPUnclampedDelayTime] as? Double) ?? (webp[kCGImagePropertyWebPDelayTime] as? Double)
        }
        return nil
    }

    private static func clamp(_ value: Double?) -> Double {
        guard let value, value.isFinite, value >= 0.011 else { return 0.1 }
        return value
    }
}

/// Breaks the CADisplayLink → target retain cycle.
private final class DisplayLinkProxy: NSObject {
    weak var target: FramePlayer?
    init(_ target: FramePlayer) { self.target = target }
    @objc func tick(_ link: CADisplayLink) { target?.tick(link) }
}

// MARK: - Cache

/// Size-capped cache of the compressed preview files (not decoded frames),
/// so scrolling back never re-downloads and memory stays small.
final class PreviewDataCache: @unchecked Sendable {
    static let shared = PreviewDataCache()
    private let cache: NSCache<NSURL, NSData> = {
        let c = NSCache<NSURL, NSData>()
        c.totalCostLimit = 96 * 1024 * 1024
        return c
    }()

    func data(for url: URL) -> Data? { cache.object(forKey: url as NSURL) as Data? }
    func store(_ data: Data, for url: URL) {
        cache.setObject(data as NSData, forKey: url as NSURL, cost: data.count)
    }
}
