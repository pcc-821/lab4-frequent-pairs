#!/usr/bin/env python3
"""Generate a reproducible synthetic market-basket dataset in four shards."""

import argparse
from pathlib import Path
import random


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--rows", type=int, default=100000)
    args = parser.parse_args()
    if args.rows < 4:
        parser.error("--rows must be at least 4")
    args.directory.mkdir(parents=True, exist_ok=False)

    rng = random.Random(42)
    catalog = [f"item{i:02d}" for i in range(1, 21)]
    for shard in range(4):
        rows = args.rows // 4 + (shard < args.rows % 4)
        with (args.directory / f"baskets-{shard:02d}.txt").open(
            "w", encoding="utf-8", newline="\n"
        ) as target:
            for _ in range(rows):
                basket = rng.sample(catalog, rng.randint(2, 5))
                draw = rng.random()
                if draw < 0.35:
                    basket.extend(("item01", "item02"))
                elif draw < 0.55:
                    basket.extend(("item03", "item04"))
                target.write(",".join(sorted(set(basket))) + "\n")


if __name__ == "__main__":
    main()
