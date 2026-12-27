//
//  MotionTiltManager.swift
//  Samae
//
//  120Hz ProMotion CADisplayLink + CoreMotion Gyroscope 3D tilt engine
//  with neutral attitude auto-baseline, manual touch drag, and 1-tap orbital demo.
//

import Foundation
import CoreMotion
import QuartzCore
import UIKit
import Combine

@MainActor
final class MotionTiltManager: ObservableObject {
    static let shared = MotionTiltManager()

    @Published private(set) var tiltX: CGFloat = 0
    @Published private(set) var tiltY: CGFloat = 0
    @Published private(set) var hasHardwareGyro: Bool = false
    @Published var isAutoOrbitDemo: Bool = false {
        didSet {
            if isAutoOrbitDemo {
                orbitPhaseStart = CACurrentMediaTime()
            }
        }
    }
    @Published private(set) var activeRefreshHz: Int = 120

    private let motionManager = CMMotionManager()
    private var lifecycle = Set<AnyCancellable>()
    private var appActive = false
    private var refreshLimit = 60
    private var displayLink: CADisplayLink?
    private var proxy: DisplayLinkProxy?

    private var activeTokens: Set<UUID> = []
    private var frameObservers: [UUID: @MainActor (CGFloat, CGFloat) -> Void] = [:]

    private var baselineRoll: Double?
    private var baselinePitch: Double?
    private var lastFrameTimestamp: CFTimeInterval = 0
    private var orbitPhaseStart: CFTimeInterval = 0

    private var isManualDragging: Bool = false
    private var manualTargetX: CGFloat = 0
    private var manualTargetY: CGFloat = 0

    private var smoothedX: CGFloat = 0
    private var smoothedY: CGFloat = 0

    private final class DisplayLinkProxy: NSObject {
        weak var owner: MotionTiltManager?
        init(owner: MotionTiltManager) {
            self.owner = owner
        }

        @objc func handleTick(_ link: CADisplayLink) {
            MainActor.assumeIsolated {
                owner?.onDisplayTick(link)
            }
        }
    }

    private init() {
        hasHardwareGyro = motionManager.isDeviceMotionAvailable
        appActive = UIApplication.shared.applicationState == .active
        refreshLimit = Self.previewHz()
        activeRefreshHz = refreshLimit
        // Keep session ownership across app switches, without polling sensors in the background.
        let center = NotificationCenter.default
        center.publisher(for: UIApplication.willResignActiveNotification)
            .merge(with: center.publisher(for: UIApplication.didEnterBackgroundNotification))
            .sink { [weak self] _ in
                // UIKit posts these on the main thread. Close the gate before
                // a pending power notification can restart sampling.
                MainActor.assumeIsolated {
                    self?.appActive = false
                    self?.pauseSampling()
                }
            }
            .store(in: &lifecycle)
        center.publisher(for: UIApplication.didBecomeActiveNotification)
            .sink { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.appActive = true
                    self?.updateSampling()
                }
            }
            .store(in: &lifecycle)
        center.publisher(for: .NSProcessInfoPowerStateDidChange)
            .sink { [weak self] _ in
                Task { @MainActor [weak self] in self?.updateSampling() }
            }
            .store(in: &lifecycle)
    }

    private static func previewHz() -> Int {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        let fps = scene?.screen.maximumFramesPerSecond ?? 60
        return min(fps > 0 ? fps : 60, ProcessInfo.processInfo.isLowPowerModeEnabled ? 60 : 120)
    }

    func startSession(token: UUID) {
        let wasEmpty = activeTokens.isEmpty
        activeTokens.insert(token)
        guard wasEmpty else { return }

        orbitPhaseStart = CACurrentMediaTime()
        updateSampling()
    }

    // Only the interactive preview is throttled. Exported media keeps its source timing.
    private func updateSampling() {
        guard !activeTokens.isEmpty else { return }
        guard appActive, UIApplication.shared.applicationState == .active else {
            pauseSampling()
            return
        }
        let hz = Self.previewHz()
        refreshLimit = hz
        if activeRefreshHz > hz { activeRefreshHz = hz }
        let available = motionManager.isDeviceMotionAvailable
        if available != hasHardwareGyro { hasHardwareGyro = available }
        if available {
            motionManager.deviceMotionUpdateInterval = 1.0 / Double(hz)
            if !motionManager.isDeviceMotionActive {
                motionManager.startDeviceMotionUpdates()
            }
        }
        let range = CAFrameRateRange(minimum: Float(min(60, hz)), maximum: Float(hz), preferred: Float(hz))
        if let displayLink {
            displayLink.preferredFrameRateRange = range
        } else {
            startDisplayLink(range: range)
        }
    }

    private func pauseSampling() {
        stopDisplayLink()
        if motionManager.isDeviceMotionActive {
            motionManager.stopDeviceMotionUpdates()
        }
        baselineRoll = nil
        baselinePitch = nil
        lastFrameTimestamp = 0
        isManualDragging = false
    }

    func stopSession(token: UUID) {
        guard activeTokens.remove(token) != nil, activeTokens.isEmpty else { return }
        pauseSampling()
        smoothedX = 0
        smoothedY = 0
        tiltX = 0
        tiltY = 0
    }

    func registerFrameObserver(token: UUID, handler: @escaping @MainActor (CGFloat, CGFloat) -> Void) {
        frameObservers[token] = handler
        handler(smoothedX, smoothedY)
    }

    func unregisterFrameObserver(token: UUID) {
        frameObservers.removeValue(forKey: token)
    }

    func recenter() {
        if let attitude = motionManager.deviceMotion?.attitude {
            baselineRoll = attitude.roll
            baselinePitch = attitude.pitch
        } else {
            baselineRoll = nil
            baselinePitch = nil
        }
        manualTargetX = 0
        manualTargetY = 0
    }

    func setManualDragTilt(x: CGFloat, y: CGFloat) {
        isManualDragging = true
        manualTargetX = max(-1.0, min(1.0, x))
        manualTargetY = max(-1.0, min(1.0, y))
    }

    func endManualDragTilt() {
        isManualDragging = false
        manualTargetX = 0
        manualTargetY = 0
    }

    private func startDisplayLink(range: CAFrameRateRange) {
        guard displayLink == nil else { return }
        let proxy = DisplayLinkProxy(owner: self)
        let link = CADisplayLink(target: proxy, selector: #selector(DisplayLinkProxy.handleTick(_:)))
        link.preferredFrameRateRange = range
        link.add(to: .main, forMode: .common)
        self.proxy = proxy
        self.displayLink = link
    }

    private func stopDisplayLink() {
        displayLink?.invalidate()
        displayLink = nil
        proxy = nil
    }

    private func onDisplayTick(_ link: CADisplayLink) {
        guard displayLink === link, appActive, !activeTokens.isEmpty else { return }
        let now = link.timestamp
        let dt: Double
        if lastFrameTimestamp > 0 {
            dt = min(0.05, max(0.002, now - lastFrameTimestamp))
        } else {
            dt = 1.0 / Double(refreshLimit)
        }
        lastFrameTimestamp = now

        let interval = link.targetTimestamp - link.timestamp
        if interval > 0.001 && interval < 0.05 {
            let instantHz = Int((1.0 / interval).rounded())
            let measuredHz = min(refreshLimit, instantHz)
            if abs(measuredHz - activeRefreshHz) >= 5 {
                activeRefreshHz = measuredHz
            }
        }

        var targetX: CGFloat = 0
        var targetY: CGFloat = 0

        if isManualDragging {
            targetX = manualTargetX
            targetY = manualTargetY
        } else if isAutoOrbitDemo {
            let t = CACurrentMediaTime() - orbitPhaseStart
            targetX = CGFloat(sin(t * 1.65) * 0.88)
            targetY = CGFloat(cos(t * 1.15) * 0.68)
        } else if hasHardwareGyro, let attitude = motionManager.deviceMotion?.attitude {
            if baselineRoll == nil || baselinePitch == nil {
                baselineRoll = attitude.roll
                baselinePitch = attitude.pitch
            }
            let dRoll = Self.wrapDeltaAngle(attitude.roll - (baselineRoll ?? 0))
            let dPitch = attitude.pitch - (baselinePitch ?? 0)
            // Gently pull baseline toward sustained posture shifts so held angles stay comfortable
            baselineRoll = (baselineRoll ?? 0) + dRoll * min(0.08, dt * 0.35)
            baselinePitch = (baselinePitch ?? 0) + dPitch * min(0.08, dt * 0.35)

            let normX = tanh(dRoll / 0.42)
            let normY = tanh(dPitch / 0.42)
            targetX = CGFloat(normX)
            targetY = CGFloat(normY)
        }

        let alpha = CGFloat(min(1.0, dt * 18.0))
        smoothedX += (targetX - smoothedX) * alpha
        smoothedY += (targetY - smoothedY) * alpha

        if abs(smoothedX) < 0.0005 && abs(targetX) < 0.0005 { smoothedX = 0 }
        if abs(smoothedY) < 0.0005 && abs(targetY) < 0.0005 { smoothedY = 0 }

        if abs(smoothedX - tiltX) > 0.0008 || abs(smoothedY - tiltY) > 0.0008 ||
            (smoothedX == 0 && tiltX != 0) || (smoothedY == 0 && tiltY != 0) {
            tiltX = smoothedX
            tiltY = smoothedY
        }

        if !frameObservers.isEmpty {
            for observer in frameObservers.values {
                observer(smoothedX, smoothedY)
            }
        }
    }

    private static func wrapDeltaAngle(_ angle: Double) -> Double {
        var delta = angle
        while delta > .pi { delta -= 2.0 * .pi }
        while delta < -.pi { delta += 2.0 * .pi }
        return delta
    }
}
