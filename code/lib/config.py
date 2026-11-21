"""Read config/config.do so that Python and Stata share one set of parameters.

config.do holds lines of the form `global name value` (value optionally in double quotes).
load_config() returns them as a dict, with numbers converted and `waves` as a list of ints.
"""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def load_config(path=ROOT / "config" / "config.do"):
    cfg = {}
    for line in Path(path).read_text().splitlines():
        m = re.match(r'\s*global\s+(\w+)\s+"?([^"]*?)"?\s*$', line)
        if not m:
            continue
        name, value = m.group(1), m.group(2).strip()
        try:
            cfg[name] = int(value)
        except ValueError:
            try:
                cfg[name] = float(value)
            except ValueError:
                cfg[name] = value
    cfg["waves"] = [int(w) for w in str(cfg["waves"]).split()]
    return cfg


if __name__ == "__main__":
    for key, value in load_config().items():
        print(f"{key:16s} {value}")
