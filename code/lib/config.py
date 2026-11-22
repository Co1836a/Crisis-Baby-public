"""Read config/config.do so that Python and Stata share one set of parameters.

config.do holds lines of the form `global name value` (value optionally in double quotes).
load_config() returns them as a dict, with numbers converted and `waves` as a list of ints.
load_profile(name) applies a named set of switches (the thesis settings, a bridge step) on top.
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


def load_profile(name, path=ROOT / "config" / "config.do"):
    """config.do with the switches of a named profile applied (Python twin of use_profile in profiles.do).

    "main" is config.do as it stands, with derived files in data/derived/. Any other name needs a line
    `global profile_<name> "switch=value ..."` in config.do; its derived files are in
    data/derived/profiles/<name>/. The result has two extra keys: `profile` and `derived` (a Path).
    """
    cfg = load_config(path)
    cfg["profile"] = name
    if name == "main":
        cfg["derived"] = ROOT / "data" / "derived"
        return cfg
    if f"profile_{name}" not in cfg:
        raise KeyError(f"config.do defines no profile_{name}")
    switches = str(cfg["profile_switches"]).split()
    for pair in str(cfg[f"profile_{name}"]).split():
        key, _, value = pair.partition("=")
        if key not in switches or not value:
            raise ValueError(f"profile_{name}: {pair} is not a switch=value pair")
        cfg[key] = value
    cfg["derived"] = ROOT / "data" / "derived" / "profiles" / name
    return cfg


def spec_tag(cfg):
    """Short name of the specification behind the main estimates: switches, pension control, sample, lambda
    grid and rule, seed. Folders of results that take long to compute (replicate fits, bootstrap draws) are
    named by it, so that results from another specification are never mixed in."""
    import hashlib
    keys = ["waves", "extract_vintage", "educ_coding", "deflation", "risk_scale", "retirement_equity",
            "return_timing", "pension_control", "age_min", "age_max", "post_start", "lambda_min", "lambda_step",
            "lambda_n", "lambda_rule", "base_seed"]
    text = ";".join(f"{k}={cfg[k]}" for k in keys)
    digest = hashlib.sha1(text.encode()).hexdigest()[:8]
    return f"{cfg['pension_control']}-{cfg['return_timing']}-{cfg['lambda_rule']}-{digest}"


if __name__ == "__main__":
    for key, value in load_config().items():
        print(f"{key:16s} {value}")
