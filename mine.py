#!/usr/bin/env python3
"""Mine frequent unordered pairs from one comma-separated basket per line."""

import argparse
from collections import Counter
from itertools import combinations, groupby
from pathlib import Path
import sys


def count_pairs(lines):
    counts = Counter()
    for line in lines:
        items = sorted({item.strip() for item in line.split(",") if item.strip()})
        counts.update(",".join(pair) for pair in combinations(items, 2))
    return counts


def emit(pair, count):
    print(f"{pair}\t{count}")


def reduce_pairs(lines, minimum):
    records = (line.rstrip("\n").split("\t", 1) for line in lines)
    for pair, group in groupby(records, key=lambda record: record[0]):
        count = sum(int(value) for _, value in group)
        if count >= minimum:
            emit(pair, count)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("serial", "mapper", "reducer"))
    parser.add_argument("min_count", type=int, nargs="?")
    parser.add_argument("files", type=Path, nargs="*")
    args = parser.parse_args()
    if args.mode == "mapper":
        for pair, count in count_pairs(sys.stdin).items():
            emit(pair, count)
        return
    if args.min_count is None or args.min_count < 1:
        parser.error("serial and reducer require a positive min_count")
    if args.mode == "reducer":
        reduce_pairs(sys.stdin, args.min_count)
        return
    if not args.files:
        parser.error("serial requires input files")
    counts = Counter()
    for path in args.files:
        with path.open(encoding="utf-8") as source:
            counts.update(count_pairs(source))
    for pair, count in sorted(counts.items()):
        if count >= args.min_count:
            emit(pair, count)


if __name__ == "__main__":
    main()
