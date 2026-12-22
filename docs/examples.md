# Six AC OPF examples

Run `test_distopf('all')` to compare BALADIN with MIPS on one partition
per network. The 70,000-bus case takes several minutes.

```matlab
% Run from the BALADIN.m project root
setup_baladin
test_distopf('all')
```

[MIPS](https://matpower.org/documentation/dev-manual/introduction.html)
is MATPOWER’s default AC OPF solver. BALADIN and MIPS both use MATLAB’s
[backslash operator](https://matpower.org/doc/mips/functions/mplinsolve.html)
(`\`) as the default linear solver.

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

In MATLAB, `test_distopf('all')` prints a second table with iteration
counts and times in seconds.
BALADIN reports sequential time and an [estimate for parallel execution](results.md#computing-times).
The MIPS column gives the elapsed time reported by `runopf`.

After `setup_baladin`, run any script in `src/example` on its own.
For example, inspect the power balance and voltage agreement across
the 40 regions of the PEGASE case.

```matlab
example_case13659pegase
```

See [solution fields](results.md) for the dispatch and branch flows.
