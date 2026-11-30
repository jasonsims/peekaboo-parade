"""The real PICO-8, when it's installed (it's commercial, so not in CI).

Runs the cart headless (`pico8 -x`) with scripted input and a button masher,
and fails on any runtime error or a frame over the CPU budget."""

import shutil

import pytest

import realpico

pytestmark = pytest.mark.skipif(not shutil.which("pico8"), reason="pico8 not installed")


def test_runs_in_real_pico8_within_cpu_budget(tmp_path):
    assert realpico.main(["--mash", "1500", "--max-cpu", "0.45", "--out", str(tmp_path)]) == 0
