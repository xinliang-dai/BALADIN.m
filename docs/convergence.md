# Convergence by region count

BALADIN passed **201 of 216 saved partitions** across 29 MATPOWER 8.1 networks.
It passed every saved split on 22 networks, some on 3 and none on 4.
MIPS solves the whole network once and passed **22 of 29 networks**.

The two groups of 22 differ. On `case9241pegase`, MIPS passed and
BALADIN failed only at 150 regions, passing the other 12 splits.
On `case_ACTIVSg70k`, BALADIN passed all 24 splits and MIPS failed.

Each BALADIN result covers [one selected split](benchmarks.md#how-we-chose-the-partitions)
for a network and region count. The **300–700** column combines nine
passing splits of `case_ACTIVSg70k`, in steps of 50.

**✓** Converged and feasible · **✗** Failed · **–** Outside the partition grid

| Case | MIPS | 2 | 5 | 10 | 20 | 30 | 40 | 50 | 60 | 70 | 80 | 90 | 100 | 150 | 200 | 250 | 300–700 |
| --- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| [case118](../src/data/partitions/case118.csv) | ✓ | ✓ | ✓ | – | – | – | – | – | – | – | – | – | – | – | – | – | – |
| [case118zh](../src/data/partitions/case118zh.csv) | **✗** | **✗** | **✗** | – | – | – | – | – | – | – | – | – | – | – | – | – | – |
| [case136ma](../src/data/partitions/case136ma.csv) | **✗** | **✗** | **✗** | – | – | – | – | – | – | – | – | – | – | – | – | – | – |
| [case141](../src/data/partitions/case141.csv) | ✓ | ✓ | ✓ | – | – | – | – | – | – | – | – | – | – | – | – | – | – |
| [case145](../src/data/partitions/case145.csv) | **✗** | **✗** | **✗** | – | – | – | – | – | – | – | – | – | – | – | – | – | – |
| [case_ACTIVSg200](../src/data/partitions/case_ACTIVSg200.csv) | ✓ | ✓ | ✓ | ✓ | – | – | – | – | – | – | – | – | – | – | – | – | – |
| [case300](../src/data/partitions/case300.csv) | ✓ | ✓ | ✓ | ✓ | – | – | – | – | – | – | – | – | – | – | – | – | – |
| [case_ACTIVSg500](../src/data/partitions/case_ACTIVSg500.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | – | – | – | – | – | – | – | – | – | – | – | – |
| [case1197](../src/data/partitions/case1197.csv) | **✗** | **✗** | **✗** | **✗** | **✗** | – | – | – | – | – | – | – | – | – | – | – | – |
| [case1354pegase](../src/data/partitions/case1354pegase.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | – | – | – | – | – | – | – | – | – | – | – | – |
| [case1888rte](../src/data/partitions/case1888rte.csv) | **✗** | ✓ | **✗** | **✗** | ✓ | ✓ | – | – | – | – | – | – | – | – | – | – | – |
| [case_ACTIVSg2000](../src/data/partitions/case_ACTIVSg2000.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | – | – | – | – | – | – | – | – | – | – |
| [case2383wp](../src/data/partitions/case2383wp.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | – | – | – | – | – | – | – | – | – | – |
| [case2736sp](../src/data/partitions/case2736sp.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | – | – | – | – | – | – | – | – | – |
| [case2737sop](../src/data/partitions/case2737sop.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | – | – | – | – | – | – | – | – | – |
| [case2746wop](../src/data/partitions/case2746wop.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | – | – | – | – | – | – | – | – | – |
| [case2746wp](../src/data/partitions/case2746wp.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | – | – | – | – | – | – | – | – | – |
| [case2869pegase](../src/data/partitions/case2869pegase.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | – | – | – | – | – | – | – | – | – |
| [case3012wp](../src/data/partitions/case3012wp.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | – | – | – | – | – | – | – | – |
| [case3120sp](../src/data/partitions/case3120sp.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | – | – | – | – | – | – | – | – |
| [case3375wp](../src/data/partitions/case3375wp.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | – | – | – | – | – | – | – | – |
| [case6468rte](../src/data/partitions/case6468rte.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | – | – | – | – |
| [case6470rte](../src/data/partitions/case6470rte.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | – | – | – | – |
| [case6495rte](../src/data/partitions/case6495rte.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | – | – | – | – |
| [case6515rte](../src/data/partitions/case6515rte.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | – | – | – | – |
| [case9241pegase](../src/data/partitions/case9241pegase.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **✗** | – | – | – |
| [case13659pegase](../src/data/partitions/case13659pegase.csv) | **✗** | ✓ | ✓ | **✗** | ✓ | ✓ | ✓ | **✗** | ✓ | ✓ | ✓ | ✓ | ✓ | – | – | – | – |
| [case_ACTIVSg25k](../src/data/partitions/case_ACTIVSg25k.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | – |
| [case_ACTIVSg70k](../src/data/partitions/case_ACTIVSg70k.csv) | **✗** | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |

Select a case name to download its [partition CSV](partitions.md#read-a-saved-assignment).
Each row gives the region count, the number of tie lines and one label
per input bus row.

## Test conditions

Each case has more than 100 in-service buses. We used the case voltages and generator dispatch, a stopping tolerance of
`1.00E-06` and a final [feasibility limit](results.md#feasibility) of `5.00E-05` p.u.
The iteration limit was 200 up to 1,000 in-service buses and 500 above 1,000.
We set `gmax = 1` for BALADIN.

[MIPS](https://matpower.org/documentation/dev-manual/introduction.html)
is MATPOWER’s default AC OPF solver. BALADIN and MIPS both use MATLAB’s
[backslash operator](https://matpower.org/doc/mips/functions/mplinsolve.html)
(`\`) as the default linear solver.

For `case13659pegase`, MIPS reported convergence with a violation of
`8.23E-05` p.u., exceeding the final limit. For `case_ACTIVSg70k`, MIPS
stopped with a numerical failure.

See [benchmark examples](benchmarks.md) for the partition grid and MATLAB calls.

## Cases outside the benchmark

| MATPOWER case | Reason |
| --- | --- |
| `case533mt_hi` | The cost data do not match the active-power cost model. |
| `case533mt_lo` | Generator costs are missing. |
| `case1951rte`, `case2848rte`, `case2868rte` | The solver does not support dispatchable loads or generator P–Q capability curves. |
| `case8387pegase` | The input contains nonfinite values outside the reactive generation limits. |
| `case_ACTIVSg10k` | The solver does not support branch angle difference limits. |
| `case_SyntheticUSA` | The solver does not support DC lines. |
