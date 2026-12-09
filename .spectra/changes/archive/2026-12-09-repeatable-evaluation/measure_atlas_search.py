"""Compare peak Python allocations for two Atlas search_text implementations."""

import asyncio
import gc
import importlib.util
import json
import statistics
import sys
import tempfile
import tracemalloc
from pathlib import Path

from atlas_aci.config import Config
from atlas_aci.enforcement import Enforcement


def load_search(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module.search_text


async def measure(before, after):
    with tempfile.TemporaryDirectory() as tmp:
        repo = Path(tmp) / "repo"
        memex = Path(tmp) / "memex"
        repo.mkdir()
        memex.mkdir()
        for number in range(2000):
            (repo / f"{number:05}.txt").write_text(("needle" + "x" * 90 + "\n") * 2)
        config = Config(repo=repo, memex_root=memex)
        peaks = {"before": [], "after": []}
        variants = [("before", before), ("after", after)]
        for pair in range(6):
            for name, search in variants[:: -1 if pair % 2 else 1]:
                enforcement = Enforcement(config)
                gc.collect()
                tracemalloc.start()
                try:
                    result = await search(
                        {"pattern": "needle", "scope": ".", "limit": 1}, config, enforcement
                    )
                    peak = tracemalloc.get_traced_memory()[1]
                finally:
                    tracemalloc.stop()
                assert len(result["matches"]) == 1 and result["overflow"]
                if pair:
                    peaks[name].append(peak)
        return {
            name: {"peaks_bytes": values, "median_bytes": statistics.median(values)}
            for name, values in peaks.items()
        }


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit("usage: measure_atlas_search.py BEFORE_MODULE.py AFTER_MODULE.py")
    print(json.dumps(asyncio.run(measure(
        load_search("before", sys.argv[1]), load_search("after", sys.argv[2])
    ))))
