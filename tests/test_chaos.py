"""Unit tests for the chaos / failover verification suite."""

import importlib.util
import unittest
from pathlib import Path

_REPO_ROOT = Path(__file__).resolve().parent.parent

# chaos-verify.py is hyphenated, so load it by file path.
_spec = importlib.util.spec_from_file_location(
    "chaos_verify", _REPO_ROOT / "scripts" / "chaos-verify.py"
)
chaos_verify = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(chaos_verify)

MAX_FAILOVER_MS = chaos_verify.MAX_FAILOVER_MS
percentile = chaos_verify.percentile
run_trials = chaos_verify.run_trials


class TestPercentile(unittest.TestCase):
    def test_median(self):
        self.assertAlmostEqual(percentile([1, 2, 3, 4, 5], 50), 3.0)

    def test_p99_of_single_value(self):
        self.assertAlmostEqual(percentile([700], 99), 700.0)


class TestChaosTrials(unittest.TestCase):
    def test_twenty_trials_pass_slos(self):
        report = run_trials(trials=20, writes=500, seed=42)
        self.assertTrue(report["passed"])
        self.assertLess(report["failover_ms"]["p99"], MAX_FAILOVER_MS)
        self.assertGreaterEqual(
            report["availability_30d"]["worst"], report["availability_30d"]["target"]
        )
        self.assertEqual(report["data_loss"]["lost_writes"], 0)
        self.assertEqual(report["data_loss"]["missing_keys_after_failover"], 0)

    def test_report_shape(self):
        report = run_trials(trials=3, writes=10, seed=1)
        self.assertEqual(report["trials"], 3)
        self.assertIn("failover_ms", report)
        self.assertIn("p99", report["failover_ms"])
        self.assertIn("slo", report)
        self.assertIn("passed", report)


if __name__ == "__main__":
    unittest.main()
