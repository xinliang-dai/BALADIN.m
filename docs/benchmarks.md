# Run the benchmarks

The [convergence table](convergence.md) covers 29 MATPOWER 8.1 networks.
Each [case CSV](partitions.md) contains the tested assignments, including
those for which BALADIN failed.

## Test the partitions

```matlab
% Run from the BALADIN.m project root
setup_baladin
report = benchmark_partitions('case118')
```

This tests both counts, 2 and 5. To select counts, pass a vector.

```matlab
report = benchmark_partitions('case1354pegase', [5 10])
```

## Compare with MIPS

Pass a case name to compare every saved partition. MIPS runs once
from the same case voltages and generator dispatch.

```matlab
test_distopf('case118')
```

For large networks, select one count or a vector of counts. Request an
output to keep the numerical results.

```matlab
report = test_distopf('case9241pegase', 50);
```

The columns `baladin_cost` and `mips_cost` give the objectives.
`baladin_viol` and `mips_viol` give the maximum violations in p.u.
MIPS retains the objective and violation when it converges, even if
`mips_passed` is false. The relative cost difference `df` is available
only when both solutions pass the final check.

The report includes `baladin_iterations` and `mips_iterations`.
`baladin_serial_s` sums regional and coordination times.
`baladin_parallel_est_s` estimates the time with one worker per region.
`mips_time_s` is the elapsed time reported by MATPOWER's `runopf`,
including model setup and result processing. All times are in seconds.

## Partition grid

We tested 2, 5, 10, 20, …, 100, 150, 200, … regions. The number of
in-service buses divided by the number of regions must meet the minimum below.

| In-service buses | Minimum average buses per region |
| ---: | ---: |
| 101–999 | 20 |
| 1,000–10,000 | 50 |
| Above 10,000 | 100 |

We tried [KaHIP](third-party.md#kahip) seeds 0, 1 and 2 in order and stopped
at the first pass. When all three failed, we kept the assignment from seed 2.
