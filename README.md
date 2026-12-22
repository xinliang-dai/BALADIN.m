# BALADIN.m [![Documentation](https://img.shields.io/badge/docs-user%20guide-11665e?logo=readthedocs&logoColor=white)](https://xinliang-dai.github.io/BALADIN.m/) [![Benchmarks by number of regions](https://img.shields.io/badge/benchmarks-by%20region%20count-285785)](https://xinliang-dai.github.io/BALADIN.m/convergence.html)

BALADIN.m extends MATPOWER to solve distributed AC optimal power flow
with Barrier ALADIN. This release solves the regions one at a time.
The paper used a parallel implementation. See
[how to read the times](https://xinliang-dai.github.io/BALADIN.m/results.html#computing-times).

## Quick start

You need MATLAB and [MATPOWER](https://matpower.org/about/get-started/).
We tested MATLAB R2025a with MATPOWER 8.1. The examples already assign each
bus to a region. You can use [KaHIP](https://xinliang-dai.github.io/BALADIN.m/third-party.html#generate-a-partition)
to create new assignments.

In MATLAB, set **Current Folder** to the folder containing `README.md` and `src`.
Run the command for your copy once per MATLAB session.

| Location of the setup file | Command |
| --- | --- |
| `setup_baladin.m` next to `README.md` (current version) | `setup_baladin` |
| `src/setup_baladin.m` (v1 download) | `addpath('src'); setup_baladin` |

Solve the nine-bus example with [`run_distopf`](https://xinliang-dai.github.io/BALADIN.m/run_distopf.html).
The `2` selects the saved split into two regions.

```matlab
opt = struct('print_level', 0);
[results, flag] = run_distopf('case9', 2, opt);
assert(flag, results.baladin.message)
fprintf('Generation cost %.5E\n', results.f)
```

<details>
<summary>Show the solver iterations</summary>

```matlab
opt = struct('print_level', 5);
[results, flag] = run_distopf('case9', 2, opt);
```

```text
iter          cost     inf_pr     inf_du  log(mu)   alpha_du   alpha_pr max_local
   1   3.23302E+03   5.09E-02   3.42E+00     -1.0   0.00E+00   0.00E+00         3
   2   5.52342E+03   8.79E-03   4.15E-01     -1.0   7.25E-01   1.00E+00         1
   3   5.26995E+03   8.29E-04   3.35E-02     -1.7   1.00E+00   1.00E+00         1
   4   5.31177E+03   3.47E-17   2.97E-03     -2.5   1.00E+00   1.00E+00         0
   5   5.31037E+03   6.94E-18   9.03E-04     -3.8   9.82E-01   1.00E+00         0
   6   5.29911E+03   2.22E-16   7.87E-03     -5.7   6.32E-01   1.00E+00         0
   7   5.29659E+03   2.08E-17   7.38E-04     -5.7   9.37E-01   9.38E-01         0
   8   5.29674E+03   6.94E-18   2.61E-03     -5.7   7.30E-01   1.00E+00         0
   9   5.29672E+03   6.94E-18   2.16E-05     -5.7   1.00E+00   1.00E+00         0
  10   5.29672E+03   0.00E+00   1.29E-07     -5.7   1.00E+00   1.00E+00         0
  11   5.29669E+03   0.00E+00   8.35E-05     -8.0   9.90E-01   9.12E-01         0
  12   5.29669E+03   0.00E+00   6.24E-07     -8.0   1.00E+00   1.00E+00         0
BALADIN.m | Serial | 2 regions | 2 tie lines
Converged.  12 iterations, cost 5.29669E+03
Power mismatch 1.07E-07 p.u. | Voltage disagreement 2.22E-16 p.u.
Serial 2.443E-01 s | Local 2.355E-01 s | Coordinator 8.835E-03 s
Estimated parallel 1.435E-01 s | Wall time 1.387E+00 s
```

The [iteration guide](https://xinliang-dai.github.io/BALADIN.m/options.html#read-the-iteration-log)
explains each column. This log and the comparison below come from separate runs.

</details>

Expect **Generation cost 5.29669E+03**. The example prints the cost only if
the solver converged and the network passed its checks.
[Read the results](https://xinliang-dai.github.io/BALADIN.m/results.html#dispatch-voltages-and-flows)
or get help with [setup](https://xinliang-dai.github.io/BALADIN.m/install.html)
and [solver errors](https://xinliang-dai.github.io/BALADIN.m/troubleshooting.html#input-and-numerical-errors).

Next, [lower a line limit in case9](docs/line-limit.md) and see why
generation cost rises. Run `example_case9_line_limit` after setup to
compare the two solutions.

## Compare BALADIN with MIPS

[MIPS](https://matpower.org/documentation/dev-manual/introduction.html)
is MATPOWER’s default AC OPF solver. BALADIN and MIPS both use MATLAB’s
[backslash operator](https://matpower.org/doc/mips/functions/mplinsolve.html)
(`\`) as the default linear solver.

```matlab
test_distopf              % Check case9 with two regions
test_distopf('case118')   % Compare all saved partitions of case118
```

Run `test_distopf('all')` to print both tables for the
[six examples](https://xinliang-dai.github.io/BALADIN.m/examples.html).
The 70,000-bus case can take several minutes.

### Costs and network violations

Read **Status** before comparing costs. **Passed** means the solver
converged and the network passed its checks. **Failed check** means the
solver converged but the result failed a final check. MATLAB shows a cost gap
only when both solvers pass. On `case9`, both costs round to `5.29669E+03`,
but the relative gap is `2.98E-08` using the full values.
See [how to read the comparison](https://xinliang-dai.github.io/BALADIN.m/benchmarks.html#compare-with-mips).

**Cost** is the total generation cost. **Violation** is the largest network
violation in per unit (p.u.). The limit is `5.00E-05` before rounding.

<table>
  <thead>
    <tr>
      <th rowspan="2" scope="col">Case</th>
      <th rowspan="2" scope="col">Regions</th>
      <th colspan="2" scope="colgroup">BALADIN</th>
      <th colspan="2" scope="colgroup">MIPS</th>
    </tr>
    <tr>
      <th scope="col">Cost</th><th scope="col">Violation (p.u.)</th>
      <th scope="col">Cost</th><th scope="col">Violation (p.u.)</th>
    </tr>
  </thead>
  <tbody align="right">
    <tr>
      <th scope="row" align="left"><code>case9</code></th><td>2</td>
      <td>5.29669E+03</td><td>1.07E-07</td>
      <td>5.29669E+03</td><td>5.66E-07</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case118</code></th><td>5</td>
      <td>1.29661E+05</td><td>8.27E-06</td>
      <td>1.29661E+05</td><td>4.69E-07</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case300</code></th><td>10</td>
      <td>7.19725E+05</td><td>7.20E-07</td>
      <td>7.19725E+05</td><td>2.76E-06</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case3375wp</code></th><td>20</td>
      <td>7.41208E+06</td><td>1.81E-07</td>
      <td>7.41207E+06</td><td>1.24E-07</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case13659pegase</code></th><td>40</td>
      <td>3.86115E+05</td><td>2.47E-07</td>
      <td>3.86117E+05<br/><strong>Failed check</strong></td><td>8.23E-05</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case_ACTIVSg70k</code></th><td>200</td>
      <td>1.64395E+07</td><td>3.62E-07</td>
      <td><strong>✗</strong> Numerical failure</td><td>1.68E-01</td>
    </tr>
  </tbody>
</table>

The [examples folder](src/example) contains a MATLAB script for each case.

On `case13659pegase`, the MIPS violation exceeded the limit. Exclude that
cost from comparisons. On `case_ACTIVSg70k`, the table shows the last
violation measured when MIPS stopped.

### Iterations and computing times

These times come from one run of `test_distopf('all')`. They vary by
machine and from run to run. **This release runs BALADIN serially.**

<table>
  <thead>
    <tr>
      <th rowspan="2" scope="col">Case</th>
      <th rowspan="2" scope="col">Regions</th>
      <th colspan="3" scope="colgroup">BALADIN</th>
      <th colspan="2" scope="colgroup">MIPS</th>
    </tr>
    <tr>
      <th scope="col">Iterations</th><th scope="col">Serial (s)</th><th scope="col">Parallel est. (s)</th>
      <th scope="col">Iterations</th><th scope="col">OPF (s)</th>
    </tr>
  </thead>
  <tbody align="right">
    <tr>
      <th scope="row" align="left"><code>case9</code></th><td>2</td>
      <td>12</td><td>0.1328</td><td>0.0786</td>
      <td>11</td><td>0.1997</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case118</code></th><td>5</td>
      <td>17</td><td>0.1347</td><td>0.0406</td>
      <td>14</td><td>0.1420</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case300</code></th><td>10</td>
      <td>30</td><td>0.4894</td><td>0.0987</td>
      <td>18</td><td>0.1884</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case3375wp</code></th><td>20</td>
      <td>33</td><td>4.4272</td><td>0.5986</td>
      <td>30</td><td>2.7732</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case13659pegase</code></th><td>40</td>
      <td>74</td><td>26.9079</td><td>2.6142</td>
      <td>44</td><td>11.3581</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case_ACTIVSg70k</code></th><td>200</td>
      <td>70</td><td>197.3839</td><td>22.0089</td>
      <td>38</td><td>64.5517</td>
    </tr>
  </tbody>
</table>

BALADIN passed all six cases. MIPS passed the first four.
**The last two MIPS times are for unsuccessful runs.**

- **Serial** sums the time BALADIN spent on all regions and coordination.
- **Parallel est.** counts only the slowest region plus coordination in
  each iteration. It assumes one worker per region and no parallel overhead.
- **MIPS OPF** is the time MATPOWER reports for `runopf`. It includes model
  setup and result processing, which the BALADIN columns exclude.

See [how to measure the full solve](https://xinliang-dai.github.io/BALADIN.m/results.html#computing-times).

## Benchmarks by number of regions

BALADIN passed **201 of 216 saved partitions** across 29 networks.
It passed every saved split on 22 networks, some on 3 and none on 4.
MIPS solves each network once and passed **22 of 29 networks**.

For each [region count](https://xinliang-dai.github.io/BALADIN.m/benchmarks.html#partition-grid),
we tried up to three KaHIP seeds.
The numbers under **BALADIN** are region counts. Each cell shows the
result for one saved split.

**✓** Converged and feasible · **✗** Failed · **–** Outside the partition grid

<table>
  <thead>
    <tr>
      <th rowspan="2" scope="col">Case</th>
      <th rowspan="2" scope="col">MIPS</th>
      <th colspan="16" scope="colgroup">BALADIN</th>
    </tr>
    <tr>
      <th scope="col">2</th><th scope="col">5</th><th scope="col">10</th><th scope="col">20</th><th scope="col">30</th><th scope="col">40</th><th scope="col">50</th><th scope="col">60</th>
      <th scope="col">70</th><th scope="col">80</th><th scope="col">90</th><th scope="col">100</th><th scope="col">150</th><th scope="col">200</th><th scope="col">250</th><th scope="col">300–700</th>
    </tr>
  </thead>
  <tbody align="center">
    <tr>
      <th scope="row" align="left"><code>case118</code></th><td>✓</td>
      <td>✓</td><td>✓</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td>
      <td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case118zh</code></th><td><strong>✗</strong></td>
      <td><strong>✗</strong></td><td><strong>✗</strong></td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td>
      <td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case136ma</code></th><td><strong>✗</strong></td>
      <td><strong>✗</strong></td><td><strong>✗</strong></td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td>
      <td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case141</code></th><td>✓</td>
      <td>✓</td><td>✓</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td>
      <td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case145</code></th><td><strong>✗</strong></td>
      <td><strong>✗</strong></td><td><strong>✗</strong></td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td>
      <td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case_ACTIVSg200</code></th><td>✓</td>
      <td>✓</td><td>✓</td><td>✓</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td>
      <td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case300</code></th><td>✓</td>
      <td>✓</td><td>✓</td><td>✓</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td>
      <td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case_ACTIVSg500</code></th><td>✓</td>
      <td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>–</td><td>–</td><td>–</td><td>–</td>
      <td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case1197</code></th><td><strong>✗</strong></td>
      <td><strong>✗</strong></td><td><strong>✗</strong></td><td><strong>✗</strong></td><td><strong>✗</strong></td><td>–</td><td>–</td><td>–</td><td>–</td>
      <td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case1354pegase</code></th><td>✓</td>
      <td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>–</td><td>–</td><td>–</td><td>–</td>
      <td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case1888rte</code></th><td><strong>✗</strong></td>
      <td>✓</td><td><strong>✗</strong></td><td><strong>✗</strong></td><td>✓</td><td>✓</td><td>–</td><td>–</td><td>–</td>
      <td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case_ACTIVSg2000</code></th><td>✓</td>
      <td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>–</td><td>–</td>
      <td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case2383wp</code></th><td>✓</td>
      <td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>–</td><td>–</td>
      <td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case2736sp</code></th><td>✓</td>
      <td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>–</td>
      <td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case2737sop</code></th><td>✓</td>
      <td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>–</td>
      <td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case2746wop</code></th><td>✓</td>
      <td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>–</td>
      <td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case2746wp</code></th><td>✓</td>
      <td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>–</td>
      <td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case2869pegase</code></th><td>✓</td>
      <td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>–</td>
      <td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case3012wp</code></th><td>✓</td>
      <td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td>
      <td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case3120sp</code></th><td>✓</td>
      <td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td>
      <td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case3375wp</code></th><td>✓</td>
      <td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td>
      <td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td><td>–</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case6468rte</code></th><td>✓</td>
      <td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td>
      <td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>–</td><td>–</td><td>–</td><td>–</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case6470rte</code></th><td>✓</td>
      <td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td>
      <td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>–</td><td>–</td><td>–</td><td>–</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case6495rte</code></th><td>✓</td>
      <td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td>
      <td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>–</td><td>–</td><td>–</td><td>–</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case6515rte</code></th><td>✓</td>
      <td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td>
      <td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>–</td><td>–</td><td>–</td><td>–</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case9241pegase</code></th><td>✓</td>
      <td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td>
      <td>✓</td><td>✓</td><td>✓</td><td>✓</td><td><strong>✗</strong></td><td>–</td><td>–</td><td>–</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case13659pegase</code></th><td><strong>✗</strong></td>
      <td>✓</td><td>✓</td><td><strong>✗</strong></td><td>✓</td><td>✓</td><td>✓</td><td><strong>✗</strong></td><td>✓</td>
      <td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>–</td><td>–</td><td>–</td><td>–</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case_ACTIVSg25k</code></th><td>✓</td>
      <td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td>
      <td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>–</td>
    </tr>
    <tr>
      <th scope="row" align="left"><code>case_ACTIVSg70k</code></th><td><strong>✗</strong></td>
      <td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td>
      <td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td><td>✓</td>
    </tr>
  </tbody>
</table>

The [partitions folder](src/data/partitions) contains one CSV file per
network. Each row gives the region count, the number of tie lines and
one region label per bus in MATPOWER order.
See [how to read a saved assignment](https://xinliang-dai.github.io/BALADIN.m/partitions.html#read-a-saved-assignment).

For `case_ACTIVSg70k`, **300–700** covers all nine region counts in steps of 50.

[Run the benchmarks](https://xinliang-dai.github.io/BALADIN.m/benchmarks.html#test-the-partitions) ·
[Test conditions](https://xinliang-dai.github.io/BALADIN.m/convergence.html#test-conditions) ·
[Excluded cases](https://xinliang-dai.github.io/BALADIN.m/convergence.html#cases-outside-the-benchmark)

## Third-party support

BALADIN.m includes the tested partitions. To generate a new partition
for a MATPOWER case, use the optional
[KaHIP interface](https://xinliang-dai.github.io/BALADIN.m/third-party.html).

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
software licenses. See the
[network references](https://xinliang-dai.github.io/BALADIN.m/citation.html#software-and-networks)
and the terms in the corresponding MATPOWER case files.
