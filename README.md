# BALADIN.m [![Documentation](https://img.shields.io/badge/docs-user%20guide-11665e?logo=readthedocs&logoColor=white)](https://xinliang-dai.github.io/BALADIN.m/) [![Benchmarks by number of regions](https://img.shields.io/badge/benchmarks-by%20region%20count-285785)](https://xinliang-dai.github.io/BALADIN.m/convergence.html)

BALADIN.m extends MATPOWER to solve distributed AC optimal power flow
with Barrier ALADIN. This release solves the regions one at a time.

## Quick start

You need MATLAB and [MATPOWER](https://matpower.org/about/get-started/).
We tested MATLAB R2025a with MATPOWER 8.1. The examples already assign each
bus to a region. You can use [KaHIP](docs/third-party.md) to create new assignments.

In MATLAB, set **Current Folder** to the folder containing `README.md` and `src`.
Run the command for your copy once per MATLAB session.

| Location of the setup file | Command |
| --- | --- |
| `setup_baladin.m` next to `README.md` (current version) | `setup_baladin` |
| `src/setup_baladin.m` (v1 download) | `addpath('src'); setup_baladin` |

Solve the nine-bus example. The `2` selects the saved split into two regions.

```matlab
opt = struct('print_level', 0);
[results, flag] = run_distopf('case9', 2, opt);
assert(flag, results.baladin.message)
fprintf('Generation cost %.2f\n', results.f)
```

Expect **Generation cost 5296.69**. The example prints the cost only if
the solver converged and the network passed its checks.
[Read the results](docs/results.md) or get help with
[setup](docs/install.md) and [solver errors](docs/troubleshooting.md).

Next, [lower a line limit in case9](docs/line-limit.md) and see why
generation cost rises. Run `example_case9_line_limit` after setup to
compare the two solutions.

<details>
<summary>Show the solver iterations</summary>

```matlab
opt = struct('print_level', 5);
[results, flag] = run_distopf('case9', 2, opt);
```

```text
iter          cost     inf_pr     inf_du  log(mu)   alpha_du   alpha_pr max_local
   1   3.23302E+03    5.1E-02    3.4E+00     -1.0    0.0E+00    0.0E+00         3
   2   5.52342E+03    8.8E-03    4.1E-01     -1.0    7.2E-01    1.0E+00         1
   3   5.26995E+03    8.3E-04    3.4E-02     -1.7    1.0E+00    1.0E+00         1
   4   5.31177E+03    3.5E-17    3.0E-03     -2.5    1.0E+00    1.0E+00         0
   5   5.31037E+03    6.9E-18    9.0E-04     -3.8    9.8E-01    1.0E+00         0
   6   5.29911E+03    2.2E-16    7.9E-03     -5.7    6.3E-01    1.0E+00         0
   7   5.29659E+03    2.1E-17    7.4E-04     -5.7    9.4E-01    9.4E-01         0
   8   5.29674E+03    6.9E-18    2.6E-03     -5.7    7.3E-01    1.0E+00         0
   9   5.29672E+03    6.9E-18    2.2E-05     -5.7    1.0E+00    1.0E+00         0
  10   5.29672E+03    0.0E+00    1.3E-07     -5.7    1.0E+00    1.0E+00         0
  11   5.29669E+03    0.0E+00    8.4E-05     -8.0    9.9E-01    9.1E-01         0
  12   5.29669E+03    0.0E+00    6.2E-07     -8.0    1.0E+00    1.0E+00         0
BALADIN.m | Serial | 2 regions | 2 tie lines
Converged.  12 iterations, cost 5296.68635982
Power mismatch 1.07e-07 p.u. | Voltage disagreement 2.22e-16 p.u.
Serial 1.411E-01 s | Local 1.372E-01 s | Coordinator 3.884E-03 s
Estimated parallel 8.211E-02 s | Wall time 9.823E-01 s
```

The [iteration guide](https://xinliang-dai.github.io/BALADIN.m/options.html#read-the-iteration-log)
explains each column. Timings vary by machine.

</details>

## Compare BALADIN with MIPS

[MIPS](https://matpower.org/documentation/dev-manual/introduction.html)
is MATPOWER’s default AC OPF solver. BALADIN and MIPS both use MATLAB’s
[backslash operator](https://matpower.org/doc/mips/functions/mplinsolve.html)
(`\`) as the default linear solver.

```matlab
test_distopf              % Check case9 with two regions
test_distopf('case118')   % Compare all saved partitions of case118
```

To reproduce all six rows below, run `test_distopf('all')`. The 70,000-bus
case can take several minutes.

Read **Status** before comparing costs. **Passed** means the solver
converged and the network passed its checks. **Failed check** means the
solver converged but the result failed a final check. MATLAB shows a cost gap
only when both solvers pass. See [how to read the comparison](docs/benchmarks.md#compare-with-mips).

In the summary below, **Obj.** is generation cost and **Viol.** is the
largest violation in per unit. The limit is `5e-5` before rounding.

| Case | Regions | BALADIN obj. | BALADIN viol. | MIPS obj. | MIPS viol. |
| --- | ---: | ---: | ---: | ---: | ---: |
| [case9](src/example/example_case9.m) | 2 | 5.29669E+03 | 1E-07 | 5.29669E+03 | 6E-07 |
| [case118](src/example/example_case118.m) | 5 | 1.29661E+05 | 8E-06 | 1.29661E+05 | 5E-07 |
| [case300](src/example/example_case300.m) | 10 | 7.19725E+05 | 7E-07 | 7.19725E+05 | 3E-06 |
| [case3375wp](src/example/example_case3375wp.m) | 20 | 7.41208E+06 | 2E-07 | 7.41207E+06 | 1E-07 |
| [case13659pegase](src/example/example_case13659pegase.m) | 40 | 3.86115E+05 | 2E-07 | 3.86117E+05 **Failed check** | 8.23E-05 |
| [case_ACTIVSg70k](src/example/example_case_ACTIVSg70k.m) | 200 | 1.64395E+07 | 4E-07 | **✗** Numerical failure | 1.68E-01 |

On `case13659pegase`, the MIPS violation exceeded the limit. Exclude that
cost from comparisons. On `case_ACTIVSg70k`, the table shows the last
violation measured when MIPS stopped.

## Benchmarks by number of regions

BALADIN passed **201 of 216 partitions**. MIPS passed **22 of 29 cases**.

**✓** Converged and feasible · **✗** Failed · **–** Outside the partition grid

| Case | MIPS | 2 | 5 | 10 | 20 | 30 | 40 | 50 | 60 | 70 | 80 | 90 | 100 | 150 | 200 | 250 | 300–700 |
| --- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| [case118](src/data/partitions/case118.csv) | ✓ | ✓ | ✓ | – | – | – | – | – | – | – | – | – | – | – | – | – | – |
| [case118zh](src/data/partitions/case118zh.csv) | **✗** | **✗** | **✗** | – | – | – | – | – | – | – | – | – | – | – | – | – | – |
| [case136ma](src/data/partitions/case136ma.csv) | **✗** | **✗** | **✗** | – | – | – | – | – | – | – | – | – | – | – | – | – | – |
| [case141](src/data/partitions/case141.csv) | ✓ | ✓ | ✓ | – | – | – | – | – | – | – | – | – | – | – | – | – | – |
| [case145](src/data/partitions/case145.csv) | **✗** | **✗** | **✗** | – | – | – | – | – | – | – | – | – | – | – | – | – | – |
| [case_ACTIVSg200](src/data/partitions/case_ACTIVSg200.csv) | ✓ | ✓ | ✓ | ✓ | – | – | – | – | – | – | – | – | – | – | – | – | – |
| [case300](src/data/partitions/case300.csv) | ✓ | ✓ | ✓ | ✓ | – | – | – | – | – | – | – | – | – | – | – | – | – |
| [case_ACTIVSg500](src/data/partitions/case_ACTIVSg500.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | – | – | – | – | – | – | – | – | – | – | – | – |
| [case1197](src/data/partitions/case1197.csv) | **✗** | **✗** | **✗** | **✗** | **✗** | – | – | – | – | – | – | – | – | – | – | – | – |
| [case1354pegase](src/data/partitions/case1354pegase.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | – | – | – | – | – | – | – | – | – | – | – | – |
| [case1888rte](src/data/partitions/case1888rte.csv) | **✗** | ✓ | **✗** | **✗** | ✓ | ✓ | – | – | – | – | – | – | – | – | – | – | – |
| [case_ACTIVSg2000](src/data/partitions/case_ACTIVSg2000.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | – | – | – | – | – | – | – | – | – | – |
| [case2383wp](src/data/partitions/case2383wp.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | – | – | – | – | – | – | – | – | – | – |
| [case2736sp](src/data/partitions/case2736sp.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | – | – | – | – | – | – | – | – | – |
| [case2737sop](src/data/partitions/case2737sop.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | – | – | – | – | – | – | – | – | – |
| [case2746wop](src/data/partitions/case2746wop.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | – | – | – | – | – | – | – | – | – |
| [case2746wp](src/data/partitions/case2746wp.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | – | – | – | – | – | – | – | – | – |
| [case2869pegase](src/data/partitions/case2869pegase.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | – | – | – | – | – | – | – | – | – |
| [case3012wp](src/data/partitions/case3012wp.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | – | – | – | – | – | – | – | – |
| [case3120sp](src/data/partitions/case3120sp.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | – | – | – | – | – | – | – | – |
| [case3375wp](src/data/partitions/case3375wp.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | – | – | – | – | – | – | – | – |
| [case6468rte](src/data/partitions/case6468rte.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | – | – | – | – |
| [case6470rte](src/data/partitions/case6470rte.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | – | – | – | – |
| [case6495rte](src/data/partitions/case6495rte.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | – | – | – | – |
| [case6515rte](src/data/partitions/case6515rte.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | – | – | – | – |
| [case9241pegase](src/data/partitions/case9241pegase.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | **✗** | – | – | – |
| [case13659pegase](src/data/partitions/case13659pegase.csv) | **✗** | ✓ | ✓ | **✗** | ✓ | ✓ | ✓ | **✗** | ✓ | ✓ | ✓ | ✓ | ✓ | – | – | – | – |
| [case_ACTIVSg25k](src/data/partitions/case_ACTIVSg25k.csv) | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | – |
| [case_ACTIVSg70k](src/data/partitions/case_ACTIVSg70k.csv) | **✗** | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ |

We used [KaHIP](docs/third-party.md#kahip) to partition all 29 networks.
Each case links to its preprocessed CSV. Each row gives the region count,
the number of tie lines and one region label per bus in MATPOWER order.

For `case_ACTIVSg70k`, **300–700** covers all nine region counts in steps of 50.

[Run the benchmarks](docs/benchmarks.md) · [Test conditions and excluded cases](https://xinliang-dai.github.io/BALADIN.m/convergence.html#test-conditions)

## Third-party support

BALADIN.m includes the tested partitions. To generate a new partition
for a MATPOWER case, use the optional [KaHIP interface](docs/third-party.md#kahip).

## Citation

If you use BALADIN.m in your research, please cite our [paper](https://arxiv.org/abs/2503.24086),
accepted for publication in *IEEE Transactions on Power Systems*.

```bibtex
@misc{dai2025distributedacopf,
  author = {Dai, Xinliang and Jiang, Yuning and Guo, Yi and Jones, Colin N. and Diehl, Moritz and Hagenmeyer, Veit},
  title  = {Distributed {AC} Optimal Power Flow: A Scalable Solution for Large-Scale Problems},
  year   = {2025},
  doi    = {10.48550/arXiv.2503.24086},
  url    = {https://arxiv.org/abs/2503.24086}
}
```

## License

The [MIT license](LICENSE) covers the original interface, examples, tests
and documentation. The [BSD 3-Clause license](src/solver/BALADIN/LICENSE)
covers the original solver in `src/solver/BALADIN/`. Retain the applicable
[third-party notices](THIRD_PARTY_NOTICES.md) when redistributing the code.

Case files, network data and partition assignments fall outside these
software licenses. See the [network references](docs/citation.md) and the
terms in the corresponding MATPOWER case files.
