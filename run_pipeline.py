"""The whole pipeline in one command, from the raw files to the paper's inputs.

    python run_pipeline.py                     every stage, in order
    python run_pipeline.py --list              print the stages and their commands; run nothing
    python run_pipeline.py --from tables       start at a stage (the earlier ones must have been run before)
    python run_pipeline.py --only output paper only the stages named
    python run_pipeline.py --skip bootstrap    every stage but the ones named
    python run_pipeline.py --only tables compare --scripts 21_summary
                                               in the stages tables and compare, only the scripts named
    --jobs N                                   processes for the replicate loops (default: rep_jobs of
                                               config/config.do; the bootstrap takes boot_jobs)

Stages, in the order they must run:

    build       Stata: the data from the raw files under the settings of config/config.do, then the Stata tests
                (lambda by value, Rubin's rules, Gate 0, the holdout seal). Unless the stage bridge is skipped,
                the same Stata run also rebuilds and re-estimates the seven steps of the bridge table.
    tests       pytest: the Python library against known truths and against the Stata build.
    search      Python: the lambda each outcome and sample chooses (10_lambda_search), the lambda pair of each
                two-period model (19_age_profiles search).
    replicates  Python: the replicate-weight fits behind the standard errors (17, 19, 20) and the grid of
                marginal effects and spreads (20_strength grid). Finished specifications are skipped.
    bootstrap   Python: the bootstrap with the lambda search redone in every draw (18_bootstrap run, collect,
                check). Finished chunks of draws are skipped.
    tables      Stata: every table of code/02_analysis (the scripts numbered 11 and above), on the data as built.
    compare     Python: each table recomputed, compared with Stata's (must print MATCH) and written as Markdown.
    bridge      Python: the lambda each bridge step would choose, and the bridge table (03_bridge_table).
    output      Python: the paper's numbers, tables and figures (code/03_output) and the exhibit map.
    paper       pdflatex on paper/main.tex, twice. Skipped with a note if pdflatex is not installed.

Time on the machine the project was built on: build with the bridge about 20 minutes, the searches about 20,
the replicate loops about an hour on two processes, the bootstrap about two and a half hours on twelve, the
Stata tables about 35 minutes, the rest minutes. Replicate fits and bootstrap draws are filed under a tag of the
specification (code/lib/config.py: spec_tag), so a second run on an unchanged specification skips them.

Stata is started through run_stata.bat on Windows (the path of the Stata program is set there); elsewhere
through the program named in the environment variable STATA_EXE, in batch mode. A Stata stage has succeeded
when its log ends with the line "Finished ..." and holds no Stata error code.

Before anything runs, the pipeline checks that the Python packages of requirements.txt can be imported and
that Stata can be found, so that a missing package does not stop it after the build. It stops at the first
command that fails and says how to go on. Every command, with its time, is
appended to output/logs/pipeline.log. Run from the project root. Nothing here opens the sealed waves.
"""
import importlib.util
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT / "code" / "lib"))

from config import load_config  # noqa: E402

ANALYSIS = ROOT / "code" / "02_analysis"
LOGS = ROOT / "output" / "logs"
STAGES = ["build", "tests", "search", "replicates", "bootstrap", "tables", "compare", "bridge", "output", "paper"]
FIRST_TABLE_SCRIPT = 11                      # scripts below this number are the gate and the bridge
ERROR_CODE = re.compile(r"^r\(\d+\);\s*$", re.M)


# ---- what there is to run -------------------------------------------------------------------------------------
def table_scripts(folder=ANALYSIS):
    """Names of the table scripts, in order: every NN_name.do of code/02_analysis with NN >= 11."""
    names = sorted(p.stem for p in folder.glob("[0-9][0-9]_*.do"))
    return [n for n in names if int(n[:2]) >= FIRST_TABLE_SCRIPT]


def twin_scripts(folder=ANALYSIS):
    """The table scripts that have a Python twin (all of them should)."""
    return [n for n in table_scripts(folder) if (folder / f"{n}.py").exists()]


def select_stages(first=None, only=(), skip=()):
    """The stages to run, in pipeline order."""
    unknown = [s for s in [first, *only, *skip] if s and s not in STAGES]
    if unknown:
        raise ValueError(f"unknown stage: {', '.join(unknown)}; stages: {', '.join(STAGES)}")
    if first and only:
        raise ValueError("--from and --only cannot be used together")
    chosen = [s for s in STAGES if s in only] if only else STAGES[STAGES.index(first) if first else 0:]
    return [s for s in chosen if s not in skip]


def stata_log_ok(text):
    """True if a Stata log shows a finished run: a line "Finished ..." and no error code r(...);."""
    return bool(re.search(r"^Finished ", text, re.M)) and not ERROR_CODE.search(text)


def python(*args):
    return ("python", [sys.executable, *map(str, args)])


def stata(logs, *args):
    return ("stata", (tuple(logs), [str(a) for a in args]))


def commands(stage, cfg, jobs, with_bridge, scripts=()):
    """The commands of a stage, each ("python", argv), ("latex", argv) or ("stata", (the logs the run must
    write, the arguments of run_all.do))."""
    a = ANALYSIS.relative_to(ROOT)
    out = Path("code") / "03_output"
    tables = [s for s in table_scripts() if not scripts or s in scripts]
    twins = [s for s in twin_scripts() if not scripts or s in scripts]
    if stage == "build":
        return [stata(["run_all.log", "run_bridge.log"], "bridge")] if with_bridge else [stata(["run_all.log"])]
    if stage == "tests":
        return [python("-m", "pytest", "-q")]
    if stage == "search":
        return [python(a / "10_lambda_search.py"), python(a / "19_age_profiles.py", "search")]
    if stage == "replicates":
        return [python(a / "17_replicate_se.py", "replicates", "--jobs", jobs),
                python(a / "19_age_profiles.py", "replicates", "--jobs", jobs),
                python(a / "20_strength.py", "replicates", "--jobs", jobs),
                python(a / "20_strength.py", "grid")]
    if stage == "bootstrap":
        return [python(a / "18_bootstrap.py", mode) for mode in ("run", "collect", "check")]
    if stage == "tables":
        return [stata(["run_only.log"], "only", *tables)] if tables else []
    if stage == "compare":
        return [python(a / f"{s}.py", mode) for s in twins for mode in ("python", "compare", "table")]
    if stage == "bridge":
        return [python(a / "03_bridge_table.py", "lambda", *str(cfg["bridge_run"]).split()),
                python(a / "03_bridge_table.py", "table")]
    if stage == "output":
        return [python(out / "paper_numbers.py"), python(out / "paper_tables.py"), python(out / "paper_figures.py"),
                python(out / "exhibit_map.py", "check")]
    if stage == "paper":
        return [("latex", ["pdflatex", "-interaction=nonstopmode", "-halt-on-error", "main.tex"])] * 2
    raise ValueError(stage)


def show(kind, what):
    if kind == "stata":
        return "stata: do run_all.do " + " ".join(what[1])
    argv = ["python" if kind == "python" else what[0], *what[1:]]
    return " ".join(str(x) for x in argv) + ("   (in paper/)" if kind == "latex" else "")


# ---- checks before anything runs --------------------------------------------------------------------------------
def missing_packages(requirements=ROOT / "requirements.txt"):
    """The lines of requirements.txt whose package cannot be imported by this Python."""
    lines = [x.strip() for x in Path(requirements).read_text().splitlines() if x.strip() and not x.startswith("#")]
    return [x for x in lines if importlib.util.find_spec(re.split(r"[=<>~!\[ ]", x)[0].replace("-", "_")) is None]


def stata_program():
    """Where Stata is expected, and whether it is there: (text for a message, found)."""
    if os.name == "nt":
        bat = ROOT / "run_stata.bat"
        m = re.search(r'^set STATA="?([^"\r\n]+)"?', bat.read_text(errors="replace"), re.M) if bat.exists() else None
        return (m.group(1) if m else "run_stata.bat"), bool(m) and Path(m.group(1)).exists()
    program = os.environ.get("STATA_EXE", "")
    return (program or "the environment variable STATA_EXE"), bool(program) and shutil.which(program) is not None


def preflight(plan):
    """Problems that would stop the run later, as messages; empty if there are none."""
    kinds = {kind for _, cmds in plan for kind, _ in cmds}
    problems = []
    if "python" in kinds:
        missing = missing_packages()
        if missing:
            problems.append("Python packages that this Python cannot import: " + ", ".join(missing) + "\n"
                            f"    install them with:  \"{sys.executable}\" -m pip install " + " ".join(missing))
    if "stata" in kinds:
        where, found = stata_program()
        if not found:
            problems.append(f"Stata was not found ({where}): set the path in run_stata.bat (Windows) or STATA_EXE")
    return problems


# ---- running --------------------------------------------------------------------------------------------------
def record(line):
    LOGS.mkdir(parents=True, exist_ok=True)
    with open(LOGS / "pipeline.log", "a", encoding="utf-8") as f:
        f.write(f"{time.strftime('%Y-%m-%d %H:%M:%S')}  {line}\n")


def run_process(argv, cwd=ROOT):
    """Run a command, pass its output through, and return (exit code, output)."""
    env = dict(os.environ, PYTHONUNBUFFERED="1")
    proc = subprocess.Popen(argv, cwd=cwd, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
                            errors="replace")
    lines = []
    for line in proc.stdout:
        sys.stdout.write(line)
        sys.stdout.flush()
        lines.append(line)
    return proc.wait(), "".join(lines)


def run_stata(logs, args):
    """Stata in batch mode on run_all.do; success is read from the logs (see the module text)."""
    if os.name == "nt":
        argv = [str(ROOT / "run_stata.bat"), *args]
    else:
        program = os.environ.get("STATA_EXE")
        if not program:
            return False, "Stata was not started: set the environment variable STATA_EXE to the Stata program."
        argv = [program, "-b", "do", "run_all.do", *args]
    paths = [LOGS / log for log in logs]
    before = [p.stat().st_mtime if p.exists() else None for p in paths]
    code, _ = run_process(argv)
    for path, old in zip(paths, before):
        if not path.exists() or path.stat().st_mtime == old:
            return False, f"Stata wrote no new {path.relative_to(ROOT)} (exit code {code}); see output/logs."
        if not stata_log_ok(path.read_text(encoding="utf-8", errors="replace")):
            return False, f"Stata stopped with an error: see the end of {path.relative_to(ROOT)}."
    return True, ""


def run_command(kind, what):
    if kind == "stata":
        return run_stata(*what)
    if kind == "latex":
        if shutil.which(what[0]) is None:
            print("pdflatex is not installed here: compile paper/main.tex elsewhere (twice).")
            return True, ""
        code, _ = run_process(what, cwd=ROOT / "paper")
        return code == 0, "pdflatex stopped with an error: see paper/main.log."
    code, output = run_process(what)
    if code != 0:
        return False, f"exit code {code}"
    if what[-1] == "compare" and "MATCH" not in output.replace("MISMATCH", ""):
        return False, "the comparison did not print MATCH"
    return True, ""


def main(argv):
    def values(flag):
        if flag not in argv:
            return []
        rest = argv[argv.index(flag) + 1:]
        return rest[:next((i for i, x in enumerate(rest) if x.startswith("--")), len(rest))]

    flags = {"--list", "--from", "--only", "--skip", "--scripts", "--jobs"}
    if any(x.startswith("--") and x not in flags for x in argv) or (argv and not argv[0].startswith("--")):
        sys.exit(__doc__)
    cfg = load_config()
    first = (values("--from") or [None])[0]
    try:
        stages = select_stages(first, values("--only"), values("--skip"))
    except ValueError as e:
        sys.exit(str(e))
    scripts = values("--scripts")
    if set(scripts) - set(table_scripts()):
        sys.exit(f"unknown script: {sorted(set(scripts) - set(table_scripts()))}; scripts: {table_scripts()}")
    jobs = int((values("--jobs") or [cfg["rep_jobs"]])[0])
    with_bridge = "bridge" in stages

    plan = [(stage, commands(stage, cfg, jobs, with_bridge, scripts)) for stage in stages]
    if "--list" in argv:
        for stage, cmds in plan:
            print(f"{stage}")
            for kind, what in cmds:
                print(f"    {show(kind, what)}")
        return
    problems = preflight(plan)
    if problems:
        sys.exit("Nothing was run.\n" + "\n".join(problems))
    record(f"pipeline started: stages {' '.join(stages)}")
    start = time.time()
    for stage, cmds in plan:
        t0 = time.time()
        print(f"\n===== {stage} =====", flush=True)
        for kind, what in cmds:
            line = show(kind, what)
            print(f"\n--- {line}", flush=True)
            t1 = time.time()
            ok, why = run_command(kind, what)
            record(f"{stage}: {line}: {'done' if ok else 'FAILED'} in {time.time() - t1:.0f} s")
            if not ok:
                print(f"\nStopped in stage {stage}: {line}\n{why}\n"
                      f"When it is fixed, go on with: python run_pipeline.py --from {stage}")
                sys.exit(1)
        print(f"\n===== {stage}: done in {(time.time() - t0) / 60:.1f} minutes =====", flush=True)
    record(f"pipeline finished in {(time.time() - start) / 60:.1f} minutes")
    print(f"\nPipeline finished in {(time.time() - start) / 60:.1f} minutes: stages {' '.join(stages)}")


if __name__ == "__main__":
    main(sys.argv[1:])
