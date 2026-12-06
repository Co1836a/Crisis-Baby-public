"""run_pipeline.py: which stages run, in which order, with which commands, and how a Stata log is read."""
import importlib.util
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("run_pipeline", ROOT / "run_pipeline.py")
rp = importlib.util.module_from_spec(spec)
spec.loader.exec_module(rp)

CFG = {"bridge_run": "thesis educ", "boot_jobs": 3, "rep_jobs": 2}


def test_stages_default_and_order():
    assert rp.select_stages() == rp.STAGES
    order = {s: i for i, s in enumerate(rp.STAGES)}
    assert order["build"] < order["search"] < order["replicates"] < order["bootstrap"] < order["tables"]
    assert order["tables"] < order["compare"] < order["output"] < order["paper"]
    assert order["bridge"] < order["output"]


def test_stages_from_only_skip():
    assert rp.select_stages(first="output") == ["output", "paper"]
    assert rp.select_stages(only=["paper", "tables"]) == ["tables", "paper"]          # pipeline order, not the order given
    assert rp.select_stages(skip=["bootstrap", "bridge"]) == [s for s in rp.STAGES if s not in ("bootstrap", "bridge")]
    assert rp.select_stages(first="compare", skip=["bridge"]) == ["compare", "output", "paper"]
    with pytest.raises(ValueError):
        rp.select_stages(only=["tabels"])
    with pytest.raises(ValueError):
        rp.select_stages(first="tables", only=["paper"])


def test_stata_log():
    good = "Started 6 Dec 2026\n=== 02_analysis/21_summary ===\n(output)\nFinished  6 Dec 2026 00:10:08\n"
    assert rp.stata_log_ok(good)
    assert not rp.stata_log_ok("Started 6 Dec 2026\nvariable x not found\nr(111);\n\nend of do-file\nr(111);\n")
    assert not rp.stata_log_ok("Started 6 Dec 2026\n(still running, or stopped without a message)\n")
    assert not rp.stata_log_ok(good + "r(198);\n")                                   # an error after the last script
    assert rp.stata_log_ok("the note mentions r(198); in a sentence\n" + good)       # not a line of its own


def test_table_scripts(tmp_path):
    for name in ("01_gate.do", "02_bridge.do", "03_bridge_table.py", "10_search.py", "11_a.do", "11_a.py",
                 "12_b.do", "notes.do", "21_z.do", "21_z.py"):
        (tmp_path / name).write_text("")
    assert rp.table_scripts(tmp_path) == ["11_a", "12_b", "21_z"]
    assert rp.twin_scripts(tmp_path) == ["11_a", "21_z"]


def test_every_table_script_has_a_twin():
    assert rp.table_scripts() and rp.table_scripts() == rp.twin_scripts()


def test_commands():
    kind, (logs, args) = rp.commands("build", CFG, 2, with_bridge=True)[0]
    assert (kind, logs, args) == ("stata", ("run_all.log", "run_bridge.log"), ["bridge"])
    assert rp.commands("build", CFG, 2, with_bridge=False)[0] == ("stata", (("run_all.log",), []))
    kind, (logs, args) = rp.commands("tables", CFG, 2, True)[0]
    assert args[0] == "only" and args[1:] == rp.table_scripts()                       # one Stata run, every table
    first = rp.table_scripts()[0]
    assert rp.commands("tables", CFG, 2, True, scripts=[first])[0][1][1] == ["only", first]
    modes = [argv[-1] for _, argv in rp.commands("compare", CFG, 2, True, scripts=[first])]
    assert modes == ["python", "compare", "table"]
    assert rp.commands("bridge", CFG, 2, True)[0][1][-3:] == ["lambda", "thesis", "educ"]
    assert "--jobs" in rp.commands("replicates", CFG, 5, True)[0][1] and "5" in rp.commands("replicates", CFG, 5, True)[0][1]
    assert [argv[-1] for _, argv in rp.commands("bootstrap", CFG, 2, True)] == ["run", "collect", "check"]
    for stage in rp.STAGES:                                                           # every stage has commands
        assert rp.commands(stage, CFG, 2, True)


def test_config_has_what_the_pipeline_reads():
    cfg = rp.load_config()
    assert int(cfg["rep_jobs"]) >= 1 and int(cfg["boot_jobs"]) >= 1 and str(cfg["bridge_run"]).split()


def test_missing_packages(tmp_path):
    req = tmp_path / "requirements.txt"
    req.write_text("pytest==9.2.0\n# a comment\n\nno_such_package_for_this_test==1.0\n")
    assert rp.missing_packages(req) == ["no_such_package_for_this_test==1.0"]
    assert rp.missing_packages() == []                     # this Python has what requirements.txt lists


def test_preflight_names_what_is_missing(monkeypatch):
    monkeypatch.setattr(rp, "missing_packages", lambda: ["pytest==9.2.0"])
    monkeypatch.setattr(rp, "stata_program", lambda: ("C:/nowhere/Stata.exe", False))
    plan = [("build", [("stata", (("run_all.log",), []))]), ("tests", [("python", ["python", "-m", "pytest"])])]
    problems = rp.preflight(plan)
    assert len(problems) == 2 and "pytest==9.2.0" in problems[0] and "pip install" in problems[0]
    assert "C:/nowhere/Stata.exe" in problems[1]
    assert rp.preflight([("paper", [("latex", ["pdflatex"])])]) == []
