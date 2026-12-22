# Six AC OPF examples

Run `test_distopf('all')` to compare BALADIN with MIPS on one partition
per network. MATLAB prints the solver results first, then the iteration
counts and times. The 70,000-bus case can take several minutes.

```matlab
% Run from the BALADIN.m project root
setup_baladin
test_distopf('all')
```

[MIPS](https://matpower.org/documentation/dev-manual/introduction.html)
is MATPOWER’s default AC OPF solver. BALADIN and MIPS both use MATLAB’s
[backslash operator](https://matpower.org/doc/mips/functions/mplinsolve.html)
(`\`) as the default linear solver.

## Costs and network violations

The MATLAB output shows [each solver’s status](benchmarks.md#compare-with-mips).
Compare costs only when both solvers pass. In this summary, **Obj.** is
generation cost and **Viol.** is the largest violation in per unit.
The limit is `5.00E-05` before rounding.

| MATLAB script | Regions | BALADIN obj. | BALADIN viol. | MIPS obj. | MIPS viol. |
| --- | ---: | ---: | ---: | ---: | ---: |
| `example_case9` | 2 | 5.29669E+03 | 1.07E-07 | 5.29669E+03 | 5.66E-07 |
| `example_case118` | 5 | 1.29661E+05 | 8.27E-06 | 1.29661E+05 | 4.69E-07 |
| `example_case300` | 10 | 7.19725E+05 | 7.20E-07 | 7.19725E+05 | 2.76E-06 |
| `example_case3375wp` | 20 | 7.41208E+06 | 1.81E-07 | 7.41207E+06 | 1.24E-07 |
| `example_case13659pegase` | 40 | 3.86115E+05 | 2.47E-07 | 3.86117E+05 **Failed check** | 8.23E-05 |
| `example_case_ACTIVSg70k` | 200 | 1.64395E+07 | 3.62E-07 | **✗** Numerical failure | 1.68E-01 |

MIPS converged after 44 iterations on `case13659pegase` but failed the
final feasibility check. On `case_ACTIVSg70k`, it stopped at iteration 38
with a numerical failure. The table shows its last measured violation.
See the [test conditions](convergence.md#test-conditions) and
[results for all saved region counts](convergence.md).

## Iterations and computing times

These times come from one run of `test_distopf('all')`. They vary by
machine and from run to run. **This release runs BALADIN serially.**

| Case | Regions | BALADIN iter. | Serial (s) | Parallel est. (s) | MIPS iter. | MIPS OPF (s) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `case9` | 2 | 12 | 0.1328 | 0.0786 | 11 | 0.1997 |
| `case118` | 5 | 17 | 0.1347 | 0.0406 | 14 | 0.1420 |
| `case300` | 10 | 30 | 0.4894 | 0.0987 | 18 | 0.1884 |
| `case3375wp` | 20 | 33 | 4.4272 | 0.5986 | 30 | 2.7732 |
| `case13659pegase` | 40 | 74 | 26.9079 | 2.6142 | 44 | 11.3581 |
| `case_ACTIVSg70k` | 200 | 70 | 197.3839 | 22.0089 | 38 | 64.5517 |

BALADIN passed all six cases. MIPS passed the first four.
**The last two MIPS times are for unsuccessful runs.**

On `case3375wp`, BALADIN spent **4.4272 s** on the 20 regions and their
coordination. For **Parallel est.**, we add the slowest regional time to
the coordination time in each iteration. Over 33 iterations that gives
**0.5986 s**. The estimate assumes one worker per region and leaves out
communication, synchronization and worker startup.

**MIPS OPF** is the time MATPOWER reports for `runopf`. It includes model
setup and result processing, which the BALADIN columns exclude. See
[what each timer measures](results.md#computing-times) before comparing
the solvers.

## Run one example

After `setup_baladin`, run any script in `src/example` on its own.
For example, inspect the power balance and voltage agreement across
the 40 regions of the PEGASE case.

```matlab
example_case13659pegase
```

See [solution fields](results.md) for the dispatch and branch flows.
