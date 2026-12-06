#!/usr/bin/env python3
"""Summarize a Time Profiler trace of the bench app's main thread.

Usage: profile.py <trace> [--top N] [--match SUBSTRING ...]

Prints the hottest functions by self time and by inclusive time. --match
limits the inclusive table to frames containing a substring (default:
Periodic symbols), which is where the library's own cost shows up.
"""
import argparse
import subprocess
import xml.etree.ElementTree as ET
from collections import Counter


def export(trace):
    xpath = '/trace-toc/run[@number="1"]/data/table[@schema="time-profile"]'
    return subprocess.run(
        ["xcrun", "xctrace", "export", "--input", trace, "--xpath", xpath],
        check=True, capture_output=True,
    ).stdout


def samples(xml_bytes):
    """Yields (thread name, weight ns, [frame names, leaf first])."""
    root = ET.fromstring(xml_bytes)
    # Repeated values are written once with an id and referenced afterwards.
    by_id = {element.get("id"): element for element in root.iter() if element.get("id") is not None}

    def resolve(element):
        ref = element.get("ref")
        return by_id[ref] if ref is not None else element

    for row in root.iter("row"):
        thread = weight = None
        frames = []
        for child in row:
            element = resolve(child)
            if child.tag == "thread":
                thread = element.get("fmt", "")
            elif child.tag == "weight":
                weight = int(element.text)
            elif child.tag in ("tagged-backtrace", "backtrace"):
                for frame in element.iter("frame"):
                    frame = resolve(frame)
                    frames.append(frame.get("name") or frame.get("addr"))
        if thread is not None and weight is not None:
            yield thread, weight, frames


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("trace")
    parser.add_argument("--top", type=int, default=25)
    parser.add_argument("--match", nargs="*", default=["Periodic"])
    args = parser.parse_args()

    self_time, inclusive, matched = Counter(), Counter(), Counter()
    total = 0
    for thread, weight, frames in samples(export(args.trace)):
        if not thread.startswith("Main Thread"):
            continue
        total += weight
        if frames:
            self_time[frames[0]] += weight
        for name in set(frames):
            inclusive[name] += weight
            if any(m in name for m in args.match):
                matched[name] += weight

    def table(title, counter):
        print(f"\n## {title}\n")
        for name, weight in counter.most_common(args.top):
            print(f"{weight / 1e6:8.0f} ms {weight / total:6.1%}  {name[:150]}")

    print(f"main thread samples: {total / 1e6:.0f} ms")
    table("Self time", self_time)
    table(f"Inclusive time, frames matching {args.match}", matched)


if __name__ == "__main__":
    main()
