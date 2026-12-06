//
//  BenchApp.swift
//
//  Copyright © 2024 Noah Kamara.
//

import Foundation
import SwiftUI
#if os(macOS)
import AppKit
#endif

/// Launch with `-bench` to run the scenarios, print a `BENCH_RESULT` JSON line,
/// and exit. Without it, the fixture is an interactive app for poking at by hand.
@main
struct BenchApp: App {
    @State private var model = FixtureModel()
    private let activity = ProcessInfo.processInfo.beginActivity(
        options: [.userInitiated, .latencyCritical, .idleDisplaySleepDisabled],
        reason: "Benchmark"
    )

    init() {
        setvbuf(stdout, nil, _IOLBF, 0)
#if os(macOS)
        // Unbundled executables start as background apps without a window.
        DispatchQueue.main.async {
            NSApp.setActivationPolicy(.regular)
            NSApp.activate()
        }
#endif
    }

    var body: some Scene {
        WindowGroup("PeriodicBench") {
            FixtureView(model: self.model)
                .task {
                    guard CommandLine.arguments.contains("-bench") else { return }
                    let report = await BenchRunner(model: model).run()
                    let encoder = JSONEncoder()
                    encoder.outputFormatting = [.sortedKeys]
                    let json = String(decoding: try! encoder.encode(report), as: UTF8.self)
                    print("BENCH_RESULT \(json)")
                    fflush(stdout)
                    exit(0)
                }
#if os(macOS)
                .frame(width: 420, height: 560)
#endif
        }
#if os(macOS)
        .windowResizability(.contentSize)
#endif
    }
}
