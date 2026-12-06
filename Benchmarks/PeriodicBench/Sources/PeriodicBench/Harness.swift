import Foundation
import Periodic
import QuartzCore
import SwiftUI
#if os(macOS)
import AppKit
#else
import UIKit
#endif

// MARK: - Timing primitives

/// Resumes at the end of the current run loop iteration, after SwiftUI and
/// Core Animation have committed (`beforeWaiting`, ordered last). Returns the
/// time the observer fired.
@MainActor
func endOfRunLoopIteration() async -> CFTimeInterval {
    await withCheckedContinuation { continuation in
        let observer = CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity.beforeWaiting.rawValue, false, CFIndex.max) { _, _ in
            continuation.resume(returning: CACurrentMediaTime())
        }
        CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
    }
}

struct Sample {
    var milliseconds: Double
    var dayBodies: Int
    var decorationBodies: Int
    /// Extra run loop iterations before the update showed up (0 = same iteration).
    var deferredIterations: Int
}

/// Applies `mutate`, then waits for the commit in which `done` becomes true.
@MainActor
func measure(_ mutate: () -> Void, until done: () -> Bool = { true }) async -> Sample {
    let days = Probe.dayBodies
    let decorations = Probe.decorationBodies
    let start = CACurrentMediaTime()
    mutate()
    var end = await endOfRunLoopIteration()
    var deferred = 0
    while !done(), deferred < 60 {
        // Wake the run loop in case nothing else will, so a missing update times out.
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(5)) {}
        end = await endOfRunLoopIteration()
        deferred += 1
    }
    return Sample(
        milliseconds: (end - start) * 1000,
        dayBodies: Probe.dayBodies - days,
        decorationBodies: Probe.decorationBodies - decorations,
        deferredIterations: deferred
    )
}

/// Records display-link frame intervals to find hitches.
@MainActor
final class FrameMonitor: NSObject {
    private var link: CADisplayLink?
    private var last: CFTimeInterval?
    private(set) var intervals: [Double] = []
    private(set) var expected: Double = 1.0 / 60

    func start() {
        intervals = []
        last = nil
        #if os(macOS)
        link = NSScreen.main?.displayLink(target: self, selector: #selector(tick(_:)))
        #else
        link = CADisplayLink(target: self, selector: #selector(tick(_:)))
        #endif
        link?.add(to: .main, forMode: .common)
    }

    func stop() {
        link?.invalidate()
        link = nil
    }

    @objc private func tick(_ link: CADisplayLink) {
        let duration = link.targetTimestamp - link.timestamp
        if duration > 0 { expected = duration }
        if let last { intervals.append(link.timestamp - last) }
        last = link.timestamp
    }

    /// Apple's hitch time ratio: milliseconds of hitch per second of frames.
    var hitchRatio: Double {
        let total = intervals.reduce(0, +)
        guard total > 0 else { return 0 }
        let hitch = intervals.reduce(0) { $0 + ($1 > expected * 1.5 ? $1 - expected : 0) }
        return hitch * 1000 / total
    }

    var hitchCount: Int { intervals.filter { $0 > expected * 1.5 }.count }
}

// MARK: - Report

struct ScenarioResult: Codable {
    var n: Int
    var medianMs: Double
    var p90Ms: Double
    var meanMs: Double
    var maxMs: Double
    var dayBodiesPerOp: Double
    var decorationBodiesPerOp: Double
    var deferredPerOp: Double
    var hitchRatioMsPerS: Double?
    var hitches: Int?

    @MainActor init(_ samples: [Sample], frames: FrameMonitor? = nil) {
        let times = samples.map(\.milliseconds).sorted()
        n = samples.count
        medianMs = times[times.count / 2]
        p90Ms = times[min(times.count - 1, Int(Double(times.count) * 0.9))]
        meanMs = times.reduce(0, +) / Double(times.count)
        maxMs = times.last ?? 0
        dayBodiesPerOp = Double(samples.map(\.dayBodies).reduce(0, +)) / Double(n)
        decorationBodiesPerOp = Double(samples.map(\.decorationBodies).reduce(0, +)) / Double(n)
        deferredPerOp = Double(samples.map(\.deferredIterations).reduce(0, +)) / Double(n)
        hitchRatioMsPerS = frames?.hitchRatio
        hitches = frames?.hitchCount
    }
}

struct BenchReport: Codable {
    var platform: String
    var device: String
    var scenarios: [String: ScenarioResult]
}

// MARK: - Scenarios

@MainActor
struct BenchRunner {
    let model: FixtureModel
    let calendar = Calendar.current

    private func settle(_ milliseconds: Int = 60) async {
        try? await Task.sleep(for: .milliseconds(milliseconds))
    }

    /// `BENCH_ONLY=<scenario>` runs one scenario with 10x the repetitions, for profiling.
    /// (An environment variable, because AppKit treats `-key value` arguments as defaults.)
    private static let only = ProcessInfo.processInfo.environment["BENCH_ONLY"]

    private func enabled(_ scenario: String) -> Bool {
        Self.only == nil || Self.only == scenario
    }

    /// Runs `operation` `warmup + count` times and keeps the last `count` samples.
    private func repeatSamples(_ count: Int, warmup: Int = 3, settleMs: Int = 60, _ operation: (Int) async -> Sample) async -> [Sample] {
        var samples: [Sample] = []
        let count = Self.only == nil ? count : count * 10
        for index in 0..<(warmup + count) {
            let sample = await operation(index)
            if ProcessInfo.processInfo.environment["BENCH_DEBUG"] != nil {
                print("sample \(index): \(sample)")
            }
            if index >= warmup { samples.append(sample) }
            await settle(settleMs)
        }
        return samples
    }

    func run() async -> BenchReport {
        await settle(1000)
        var results: [String: ScenarioResult] = [:]

        // Showing the calendar from nothing.
        if enabled("mount") { results["mount"] = ScenarioResult(await repeatSamples(12) { _ in
            model.isShown = false
            await settle()
            let before = Probe.dayBodies
            return await measure({ model.isShown = true }, until: { Probe.dayBodies > before })
        }) }
        await settle(300)

        // Tapping a day. Ideally only the old and new selected days re-render.
        if enabled("select") { results["select"] = ScenarioResult(await repeatSamples(40) { index in
            let date = CalendarDate(year: 2026, month: 12, day: 1 + index % 27)
            let before = Probe.dayBodies
            return await measure({ model.selection = date }, until: { Probe.dayBodies > before })
        }) }

        // Unrelated state in the parent. Ideally no day re-renders.
        if enabled("parentUpdate") { results["parentUpdate"] = ScenarioResult(await repeatSamples(40) { _ in
            await measure { model.tick += 1 }
        }) }

        // New data for the visible range, as after a fetch.
        if enabled("dataReload") { results["dataReload"] = ScenarioResult(await repeatSamples(20) { index in
            let before = Probe.decorationBodies
            return await measure({
                model.seed = index + 1
                model.loadEvents(calendar: calendar)
            }, until: { Probe.decorationBodies > before })
        }) }

        // Paging forward month by month, animated, with data loading per page.
        if enabled("paging") {
            let frames = FrameMonitor()
            frames.start()
            results["paging"] = ScenarioResult(await repeatSamples(12, warmup: 2, settleMs: 500) { _ in
                let before = Probe.dayBodies
                return await measure({ model.month = model.month.adding(months: 1, in: calendar) }, until: { Probe.dayBodies > before })
            }, frames: frames)
            frames.stop()
        }

        // Jumping far away, which re-centers the page range.
        if enabled("jump") { results["jump"] = ScenarioResult(await repeatSamples(8, warmup: 1, settleMs: 300) { index in
            let before = Probe.dayBodies
            let offset = index.isMultiple(of: 2) ? 300 : -300
            return await measure({ model.month = model.month.adding(months: offset, in: calendar) }, until: { Probe.dayBodies > before })
        }) }

        return BenchReport(platform: Self.platform, device: Self.device, scenarios: results)
    }

    static var platform: String {
        #if os(macOS)
        "macOS"
        #else
        "iOS Simulator"
        #endif
    }

    static var device: String {
        #if os(macOS)
        Host.current().localizedName ?? "Mac"
        #else
        ProcessInfo.processInfo.environment["SIMULATOR_DEVICE_NAME"] ?? UIDevice.current.model
        #endif
    }
}
