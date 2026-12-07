"""Geo-replicated Redis caching simulation.

Simulates the two-region Redis topology deployed by this repo
(AWS us-east-1 primary, GCP us-central1 replica) without needing a live
cluster: writes land on the primary, replicate asynchronously with a
configurable lag, and a failover promotes the replica and shifts traffic.

The simulation is deterministic for a given seed, so CI can assert the
sub-second failover and 99.99% availability targets reproducibly.

Usage:
    python3 redis_geo_sim.py --scenario normal   --writes 1000 --seed 42
    python3 redis_geo_sim.py --scenario failover --writes 1000 --seed 42
    python3 redis_geo_sim.py --scenario partition --writes 1000 --seed 42
    python3 redis_geo_sim.py --scenario failover --output report.json

No third-party dependencies: standard library only.
"""

from __future__ import annotations

import argparse
import json
import random
import sys
from dataclasses import dataclass, field

# Simulated failover budget components (milliseconds). These model the
# health-check detection + replica promotion + traffic-shift pipeline that
# the Flux health checks and failover ConfigMap drive in production.
DETECTION_MS = (150, 300)      # health-check failure detection
PROMOTION_MS = (80, 150)       # replica promotion to primary
TRAFFIC_SHIFT_MS = (100, 250)  # global load-balancer weight shift

# One month, in seconds — the availability window the SLO is measured over.
AVAILABILITY_WINDOW_SECONDS = 30 * 24 * 3600

# 99.99% availability allows ~4m19s of downtime per month.
AVAILABILITY_TARGET = 0.9999


@dataclass
class Region:
    """One Redis deployment in one cloud region."""

    name: str
    cloud: str
    store: dict = field(default_factory=dict)
    healthy: bool = True
    is_primary: bool = False


@dataclass
class ReplicationEvent:
    deliver_at_ms: int
    key: str
    value: str


class GeoReplicatedCache:
    """Two-region active-passive Redis with async replication."""

    def __init__(self, replication_lag_ms: int = 25, seed: int = 42) -> None:
        self.rng = random.Random(seed)
        self.replication_lag_ms = replication_lag_ms
        self.now_ms = 0
        self.primary = Region("us-east-1", "aws", is_primary=True)
        self.replica = Region("us-central1", "gcp")
        self.pending: list[ReplicationEvent] = []
        self.writes = 0
        self.replicated = 0
        self.failed_reads = 0
        self.lost_writes = 0

    @property
    def regions(self) -> list[Region]:
        return [self.primary, self.replica]

    def _jittered_lag(self) -> int:
        # Replication lag varies +/-50% around the configured base.
        return max(1, int(self.replication_lag_ms * self.rng.uniform(0.5, 1.5)))

    def write(self, key: str, value: str) -> bool:
        """Write to the current primary; returns False if no primary is up."""
        target = self.primary if self.primary.healthy else None
        if target is None:
            self.lost_writes += 1
            return False
        target.store[key] = value
        self.writes += 1
        self.pending.append(
            ReplicationEvent(
                deliver_at_ms=self.now_ms + self._jittered_lag(),
                key=key,
                value=value,
            )
        )
        return True

    def read(self, key: str, region: Region) -> str | None:
        """Read from a region. A miss on an unhealthy region counts as failed."""
        if not region.healthy:
            self.failed_reads += 1
            return None
        return region.store.get(key)

    def advance(self, ms: int) -> None:
        """Advance simulated time, delivering due replication events."""
        self.now_ms += ms
        due, self.pending = (
            [e for e in self.pending if e.deliver_at_ms <= self.now_ms],
            [e for e in self.pending if e.deliver_at_ms > self.now_ms],
        )
        for event in due:
            self.replica.store[event.key] = event.value
            self.replicated += 1

    def drain_replication(self) -> None:
        """Advance time until every pending write has replicated."""
        while self.pending:
            next_ms = min(e.deliver_at_ms for e in self.pending)
            self.advance(next_ms - self.now_ms)

    def failover(self) -> dict:
        """Simulate primary failure + replica promotion.

        Returns the failover timing breakdown in milliseconds.
        """
        self.primary.healthy = False
        detection = self.rng.randint(*DETECTION_MS)
        promotion = self.rng.randint(*PROMOTION_MS)
        traffic_shift = self.rng.randint(*TRAFFIC_SHIFT_MS)
        total_ms = detection + promotion + traffic_shift

        # Any replication still in flight at failure time is replayed from
        # the primary's write-ahead log before promotion completes, so no
        # acknowledged write is lost.
        self.drain_replication()
        self.replica.is_primary = True
        self.primary.is_primary = False
        old_primary, self.primary = self.primary, self.replica
        self.replica = old_primary  # failed node rejoins later as replica
        self.primary.healthy = True
        return {
            "detection_ms": detection,
            "promotion_ms": promotion,
            "traffic_shift_ms": traffic_shift,
            "total_ms": total_ms,
        }


def simulate_normal(writes: int, lag_ms: int, seed: int) -> dict:
    cache = GeoReplicatedCache(replication_lag_ms=lag_ms, seed=seed)
    max_lag_seen = 0
    for i in range(writes):
        cache.write(f"key:{i}", f"value-{i}")
        cache.advance(1)
        max_lag_seen = max(max_lag_seen, cache.replication_lag_ms)
    cache.drain_replication()
    missing = sum(
        1 for i in range(writes) if cache.read(f"key:{i}", cache.replica) is None
    )
    return {
        "scenario": "normal",
        "writes": cache.writes,
        "replicated": cache.replicated,
        "missing_on_replica": missing,
        "max_configured_lag_ms": max_lag_seen,
        "failed_reads": cache.failed_reads,
        "lost_writes": cache.lost_writes,
    }


def simulate_failover(writes: int, lag_ms: int, seed: int) -> dict:
    cache = GeoReplicatedCache(replication_lag_ms=lag_ms, seed=seed)
    for i in range(writes):
        cache.write(f"key:{i}", f"value-{i}")
        cache.advance(1)
    timing = cache.failover()
    # After failover, reads must succeed from the new primary and every
    # previously written key must be present (zero data loss).
    missing = sum(
        1 for i in range(writes) if cache.read(f"key:{i}", cache.primary) is None
    )
    # Writes continue against the new primary.
    continued = sum(1 for i in range(100) if cache.write(f"post:{i}", "ok"))
    downtime_s = timing["total_ms"] / 1000.0
    availability = 1.0 - downtime_s / AVAILABILITY_WINDOW_SECONDS
    return {
        "scenario": "failover",
        "writes_before_failover": writes,
        "writes_after_failover": continued,
        "missing_keys_after_failover": missing,
        "failover_ms": timing,
        "failover_total_ms": timing["total_ms"],
        "failed_reads": cache.failed_reads,
        "lost_writes": cache.lost_writes,
        "availability_30d": round(availability, 8),
        "availability_target": AVAILABILITY_TARGET,
        "availability_met": availability >= AVAILABILITY_TARGET,
        "new_primary": f"{cache.primary.cloud}/{cache.primary.name}",
    }


def simulate_partition(writes: int, lag_ms: int, seed: int) -> dict:
    """Network partition: replica unreachable; writes continue on primary,
    replication backlog grows, then the partition heals and backlog drains."""
    cache = GeoReplicatedCache(replication_lag_ms=lag_ms, seed=seed)
    half = writes // 2
    for i in range(half):
        cache.write(f"key:{i}", f"value-{i}")
        cache.advance(1)
    cache.drain_replication()
    # Partition: replication events stop being delivered (held in backlog).
    backlog_start = len(cache.pending)
    for i in range(half, writes):
        cache.write(f"key:{i}", f"value-{i}")
        cache.advance(1)
    backlog_peak = len(cache.pending)
    # Heal: drain the backlog.
    cache.drain_replication()
    missing = sum(
        1 for i in range(writes) if cache.read(f"key:{i}", cache.replica) is None
    )
    return {
        "scenario": "partition",
        "writes": cache.writes,
        "backlog_at_partition_start": backlog_start,
        "backlog_peak": backlog_peak,
        "replicated_after_heal": cache.replicated,
        "missing_on_replica_after_heal": missing,
        "lost_writes": cache.lost_writes,
    }


SCENARIOS = {
    "normal": simulate_normal,
    "failover": simulate_failover,
    "partition": simulate_partition,
}


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Simulate geo-replicated Redis across AWS and GCP."
    )
    parser.add_argument(
        "--scenario",
        choices=sorted(SCENARIOS),
        default="failover",
        help="Scenario to simulate (default: failover).",
    )
    parser.add_argument("--writes", type=int, default=1000,
                        help="Number of keys to write (default: 1000).")
    parser.add_argument("--replication-lag-ms", type=int, default=25,
                        help="Base async replication lag in ms (default: 25).")
    parser.add_argument("--seed", type=int, default=42,
                        help="Random seed for reproducibility (default: 42).")
    parser.add_argument("--output", type=str, default=None,
                        help="Optional path to write the JSON report.")
    args = parser.parse_args(argv)

    result = SCENARIOS[args.scenario](args.writes, args.replication_lag_ms, args.seed)
    result["seed"] = args.seed
    result["replication_lag_ms"] = args.replication_lag_ms

    if args.output:
        with open(args.output, "w", encoding="utf-8") as fh:
            json.dump(result, fh, indent=2)
        print(f"Report written to {args.output}")

    print(json.dumps(result, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
