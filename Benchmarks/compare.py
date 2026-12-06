#!/usr/bin/env python3
"""Compare benchmark runs: compare.py <baseline-label> <label> [<label> ...]

Prints, per platform and scenario, median commit time and day bodies per
operation for each run, with the change relative to the baseline.
"""
import json
import sys
from pathlib import Path

RESULTS = Path(__file__).parent / "results"
METRICS = [("medianMs", "ms"), ("p90Ms", "p90"), ("dayBodiesPerOp", "days/op")]


def load(label, platform):
    path = RESULTS / f"{label}-{platform}.json"
    return json.loads(path.read_text())["scenarios"] if path.exists() else None


def fmt(value, base):
    if value is None:
        return "-"
    text = f"{value:.1f}"
    if base is not None and base > 0 and value != base:
        text += f" ({(value - base) / base:+.0%})"
    return text


def main(labels):
    for platform in ("macos", "ios"):
        runs = [(label, load(label, platform)) for label in labels]
        runs = [(label, data) for label, data in runs if data]
        if not runs:
            continue
        base = runs[0][1]
        print(f"\n## {platform}\n")
        header = ["scenario", "metric"] + [label for label, _ in runs]
        print("| " + " | ".join(header) + " |")
        print("|" + "---|" * len(header))
        for scenario in sorted(base):
            metrics = list(METRICS)
            if base[scenario].get("hitchRatioMsPerS") is not None:
                metrics.append(("hitchRatioMsPerS", "hitch ms/s"))
            for key, name in metrics:
                cells = [fmt(data.get(scenario, {}).get(key), base[scenario].get(key)) for _, data in runs]
                print(f"| {scenario} | {name} | " + " | ".join(cells) + " |")


if __name__ == "__main__":
    main(sys.argv[1:] or ["baseline"])
