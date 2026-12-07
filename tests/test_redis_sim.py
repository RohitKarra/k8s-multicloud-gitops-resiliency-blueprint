"""Unit tests for the geo-replicated Redis simulator."""

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "redis-geo" / "simulator"))

from redis_geo_sim import (  # noqa: E402
    AVAILABILITY_TARGET,
    GeoReplicatedCache,
    simulate_failover,
    simulate_normal,
    simulate_partition,
)


class TestGeoReplicatedCache(unittest.TestCase):
    def test_write_replicates_to_replica(self):
        cache = GeoReplicatedCache(replication_lag_ms=25, seed=1)
        cache.write("k1", "v1")
        cache.drain_replication()
        self.assertEqual(cache.read("k1", cache.replica), "v1")

    def test_read_before_replication_misses(self):
        cache = GeoReplicatedCache(replication_lag_ms=1000, seed=1)
        cache.write("k1", "v1")
        # No time advanced: replication has not arrived yet.
        self.assertIsNone(cache.read("k1", cache.replica))
        cache.drain_replication()
        self.assertEqual(cache.read("k1", cache.replica), "v1")

    def test_read_from_primary_is_immediate(self):
        cache = GeoReplicatedCache(seed=1)
        cache.write("k1", "v1")
        self.assertEqual(cache.read("k1", cache.primary), "v1")

    def test_failover_promotes_replica_with_zero_data_loss(self):
        cache = GeoReplicatedCache(seed=7)
        for i in range(100):
            cache.write(f"key:{i}", f"value-{i}")
        timing = cache.failover()
        self.assertLess(timing["total_ms"], 1000, "failover must be sub-second")
        self.assertEqual(cache.primary.cloud, "gcp")
        self.assertEqual(cache.primary.name, "us-central1")
        for i in range(100):
            self.assertEqual(cache.read(f"key:{i}", cache.primary), f"value-{i}")

    def test_writes_continue_after_failover(self):
        cache = GeoReplicatedCache(seed=7)
        cache.write("before", "1")
        cache.failover()
        self.assertTrue(cache.write("after", "2"))
        self.assertEqual(cache.read("after", cache.primary), "2")
        self.assertEqual(cache.lost_writes, 0)

    def test_deterministic_for_same_seed(self):
        a = simulate_failover(writes=500, lag_ms=25, seed=99)
        b = simulate_failover(writes=500, lag_ms=25, seed=99)
        self.assertEqual(a, b)


class TestScenarios(unittest.TestCase):
    def test_normal_scenario_replicates_everything(self):
        result = simulate_normal(writes=500, lag_ms=25, seed=42)
        self.assertEqual(result["missing_on_replica"], 0)
        self.assertEqual(result["replicated"], 500)
        self.assertEqual(result["lost_writes"], 0)

    def test_failover_scenario_meets_slos(self):
        result = simulate_failover(writes=1000, lag_ms=25, seed=42)
        self.assertLess(result["failover_total_ms"], 1000)
        self.assertEqual(result["missing_keys_after_failover"], 0)
        self.assertEqual(result["lost_writes"], 0)
        self.assertGreaterEqual(result["availability_30d"], AVAILABILITY_TARGET)
        self.assertTrue(result["availability_met"])
        self.assertEqual(result["new_primary"], "gcp/us-central1")

    def test_partition_heals_with_zero_loss(self):
        result = simulate_partition(writes=500, lag_ms=25, seed=42)
        self.assertGreater(result["backlog_peak"], 0)
        self.assertEqual(result["missing_on_replica_after_heal"], 0)
        self.assertEqual(result["replicated_after_heal"], 500)
        self.assertEqual(result["lost_writes"], 0)


if __name__ == "__main__":
    unittest.main()
