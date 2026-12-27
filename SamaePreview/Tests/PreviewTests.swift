import XCTest
import ImageIO
import UniformTypeIdentifiers
import UIKit
@testable import SamaePreview

final class PreviewTests: XCTestCase {
    private func field<T>(_ object: Any, _ label: String, as: T.Type) throws -> T {
        let child = try XCTUnwrap(Mirror(reflecting: object).children.first { $0.label == label })
        return try XCTUnwrap(child.value as? T)
    }

    @MainActor private func gif(_ durations: [Double]) throws -> Data {
        let data = NSMutableData()
        let dest = try XCTUnwrap(CGImageDestinationCreateWithData(data, UTType.gif.identifier as CFString, durations.count, nil))
        for (i, seconds) in durations.enumerated() {
            let image = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 4)).image { context in
                (i == 0 ? UIColor.red : UIColor.blue).setFill()
                context.fill(CGRect(x: 0, y: 0, width: 4, height: 4))
            }
            let options: [CFString: Any] = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: seconds]]
            CGImageDestinationAddImage(dest, try XCTUnwrap(image.cgImage), options as CFDictionary)
        }
        XCTAssertTrue(CGImageDestinationFinalize(dest))
        return data as Data
    }

    @MainActor func testStaticAndDisabledOnlyDecodePoster() throws {
        let still = try gif([0.2])
        let moving = try gif([0.1, 0.2])
        for (data, animate) in [(still, true), (moving, false)] {
            let p = try XCTUnwrap(FramePlayer(data: data, maxPixelSize: 720, animated: animate))
            XCTAssertFalse(p.isAnimated)
            XCTAssertNotNil(p.frame(at: 0))
            XCTAssertTrue(try field(p, "delays", as: [Double].self).isEmpty)
            p.start()
            defer { p.stop() }
            XCTAssertNil(try field(p, "link", as: CADisplayLink?.self))
        }
    }

    @MainActor func testGIFDurationThresholdAndSingleDisplayLink() throws {
        for (delays, eligible) in [([0.1, 0.2], true), ([0.09, 0.2], false)] {
            let data = try gif(delays)
            let p = try XCTUnwrap(FramePlayer(data: data, maxPixelSize: 720))
            XCTAssertTrue(p.isAnimated)
            XCTAssertEqual(try field(p, "canReduceRate", as: Bool.self), eligible)
            p.start()
            defer { p.stop() }
            let first = try field(p, "link", as: CADisplayLink.self)
            p.start()
            p.adjustRate()
            XCTAssertTrue(try field(p, "link", as: CADisplayLink.self) === first)
            let limit: Float = eligible && ProcessInfo.processInfo.isLowPowerModeEnabled ? 15 : 30
            XCTAssertEqual(first.preferredFrameRateRange.maximum, limit)
            p.stop()
            XCTAssertNil(try field(p, "link", as: CADisplayLink?.self))
        }
    }

    @MainActor func testSessionOwnershipAndPause() throws {
        let manager = MotionTiltManager.shared
        let a = UUID(), b = UUID()
        let center = NotificationCenter.default
        defer {
            manager.stopSession(token: a)
            manager.stopSession(token: b)
            center.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        }
        manager.startSession(token: a)
        manager.startSession(token: a)
        manager.startSession(token: b)
        XCTAssertEqual(try field(manager, "activeTokens", as: Set<UUID>.self), Set([a, b]))
        center.post(name: UIApplication.willResignActiveNotification, object: nil)
        XCTAssertNil(try field(manager, "displayLink", as: CADisplayLink?.self))
        manager.stopSession(token: a)
        XCTAssertEqual(try field(manager, "activeTokens", as: Set<UUID>.self), Set([b]))
        center.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        if UIApplication.shared.applicationState == .active {
            let link = try field(manager, "displayLink", as: CADisplayLink.self)
            XCTAssertLessThanOrEqual(link.preferredFrameRateRange.maximum, ProcessInfo.processInfo.isLowPowerModeEnabled ? 60 : 120)
        }
        manager.stopSession(token: b)
        center.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        XCTAssertNil(try field(manager, "displayLink", as: CADisplayLink?.self))
        XCTAssertTrue(try field(manager, "activeTokens", as: Set<UUID>.self).isEmpty)
    }
}
