# Run the benchmarks

The [convergence table](convergence.md) covers 29 MATPOWER 8.1 networks.
Each [case CSV](partitions.md) contains the tested assignments, including
those for which BALADIN failed.

## Test the partitions

```matlab
% Run from the BALADIN.m project root
setup_baladin
report = benchmark_partitions('case118');
report(:, {'regions','outcome'})
```

This tests both counts, 2 and 5. To select counts, pass a vector.

```matlab
report = benchmark_partitions('case1354pegase', [5 10]);
report(:, {'regions','outcome'})
```

`report.outcome` gives the result for each partition. Read `report.status`
for the full BALADIN message, including any numerical error.

## Compare with MIPS

Pass a case name to compare every saved partition. MIPS runs once
from the same case voltages and generator dispatch.

```matlab
test_distopf('case118')
```

Read **Status** first. MATLAB prints one BALADIN row per region count and
one MIPS row for the whole network. **Iter/limit** shows how many iterations
the solver used and how many it was allowed.

| Status | What it means |
| --- | --- |
| Passed | The solver converged and the network passed its checks. |
| Failed check | The solver converged, but the result failed a final check. Exclude its cost from comparisons. |
| Iteration limit | The solver used all its iterations without converging. |
| Numerical failure | A numerical problem stopped the solve. A dash marks a missing value. |
| Did not converge | MIPS stopped without a more specific reason. |

The final check uses the full value before rounding. For example, on
`case13659pegase` with 40 regions, MIPS returned a cost of `3.86117E+05`.
Its violation of `8.23E-05` p.u. exceeds `5.00E-05`, so the cost gap is blank.

For large networks, select one count or a vector of counts. Request an
output to keep the numerical results.

```matlab
report = test_distopf('case13659pegase', 40);
report(:, {'baladin_status','mips_status'})
fprintf('MIPS violation %.2E p.u.\n', report.mips_viol)
```

The returned table has one row per partition. `baladin_passed` and
`mips_passed` must both be true to compare `baladin_cost` and `mips_cost`.
The cost gap `df` is the absolute cost difference divided by the absolute
MIPS cost. If the reference is zero, it is the absolute difference.
A blank gap on screen is `NaN` in the table. On `case9`, both costs
print as `5.29669E+03`. The gap is `2.98E-08` because it uses the full values.

`baladin_viol` and `mips_viol` keep measured violations even on failed runs.
`baladin_message` gives the original BALADIN message. For the full MATLAB
matrix warnings, call `compare_mips_baladin` directly. `test_distopf` hides
repeated warnings about singular and nearly singular matrices during the
comparison and restores your settings afterward.

The two solvers share the starting voltages (`start`), iteration limit
(`max_iter`) and final tolerance (`feasibility_tol`). See
[solver settings](options.md#compare-two-starts) for individual runs.

## Iterations and computing times

Run `test_distopf('all')` without an output argument to print the
[six examples and their times](examples.md#iterations-and-computing-times).
To save the same columns for one case, use the report above.

| Printed column | Report field | What it measures |
| --- | --- | --- |
| BALADIN iter. | `baladin_iterations` | Outer iterations across all regions |
| Serial (s) | `baladin_serial_s` | Time spent on all regions and coordination |
| Parallel est. (s) | `baladin_parallel_est_s` | Slowest region plus coordination in each iteration, summed over the serial run |
| MIPS iter. | `mips_iterations` | MIPS iterations on the full network |
| MIPS OPF (s) | `mips_time_s` | Time reported by MATPOWER's `runopf`, including model setup and result processing |

Check both statuses before comparing times. A failed run can still have
a time and iteration count. See [how the timers work](results.md#computing-times).

## How we chose the partitions

For each network and region count, we tried [KaHIP](third-party.md#kahip)
seeds 0, 1 and 2 in that order. We saved the first split that passed
BALADIN's checks. If all three failed, we saved the split from seed 2
and marked it as failed.

The [convergence table](convergence.md) counts each saved split once.
It cannot tell you how often a random split would pass. To repeat a
row, use the saved labels. The CSV does not record the seed or earlier trials.

## Partition grid

We tested 2, 5, 10, 20, …, 100, 150, 200, … regions. The number of
in-service buses divided by the number of regions must meet the minimum below.

| In-service buses | Minimum average buses per region |
| ---: | ---: |
| 101–999 | 20 |
| 1,000–10,000 | 50 |
| Above 10,000 | 100 |
