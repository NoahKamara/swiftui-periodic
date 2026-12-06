# Benchmarks

`PeriodicBench` is a fixture app that uses the library the way an app would:
a paged `CalendarView` with a title, weekday row, month grid with event dots,
a disabled-date rule, a selection, and data loaded for the visible range. The
app has a benchmark mode that runs scripted scenarios and prints JSON.

## Running

```sh
Benchmarks/bench.sh <label> [macos] [ios]              # build, run, write results/<label>-<platform>.json
Benchmarks/bench.sh <label> --vs <previous-label>      # run the previous label's build alternately
Benchmarks/compare.py <previous>@<label> <label>       # compare an interleaved pair
Benchmarks/profile.py <trace> --match Day Month        # summarize a Time Profiler trace
```

Builds run in release. iOS runs on a simulator (`SIMULATOR`, default
"iPhone 18 Pro"); the script wraps the SwiftPM executable in an app bundle.
`RUNS` sets launches per build (default 3); each metric is the median across
launches.

Use `--vs` for decisions. Timing drifts with background load by ±10–30%
between separate runs; running two builds alternately cancels most of that.
The `days/op` counts are exact and the most reliable signal.

To profile one scenario with 10× the repetitions:

```sh
xcrun xctrace record --template 'Time Profiler' --output /tmp/x.trace \
    --env BENCH_ONLY=paging --launch -- Benchmarks/PeriodicBench/.build/release/PeriodicBench -bench
Benchmarks/profile.py /tmp/x.trace --match Day Month CalendarView
```

## Scenarios

| Scenario | What it does | Ideal `days/op` |
|---|---|---|
| mount | Show the calendar from nothing | 42 per live page |
| select | Change the selected day | 2 |
| parentUpdate | Change parent state the calendar doesn't use | 0 |
| dataReload | Replace event data for the visible range | days whose data changed |
| paging | Animated page flip to the next month, which loads its data | 42 (new page) + changed days |
| jump | Jump 300 months, beyond the page range | 42 |

`ms` is the time from the state change to the end of the run-loop iteration in
which SwiftUI committed it. `hitch ms/s` is Apple's hitch time ratio, from
display-link frame intervals during paging.

See [RESULTS.md](RESULTS.md) for the hill-climb log.
