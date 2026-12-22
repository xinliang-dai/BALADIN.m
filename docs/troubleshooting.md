# Troubleshooting

## MATLAB cannot find a function

After [setting up BALADIN.m](install.md), check which files MATLAB finds first.

```matlab
which setup_baladin -all
which run_distopf -all
which baladin_options -all
which loadcase -all
which makeYbus -all
which runopf -all
```

The first three functions should belong to one BALADIN.m checkout and the
last three to one [MATPOWER installation](https://matpower.org/).

## Input and numerical errors

| Error identifier | What to check |
| --- | --- |
| `baladin:matpower` | Check that MATLAB can find [MATPOWER](https://matpower.org/). |
| `baladin:option` | Check [option names and values](options.md). |
| `baladin:region` | Choose a [saved count](partitions.md) for a case name. For an edited case, check [label order](partitions.md#supply-a-vector). |
| `baladin:internal` | Change equipment status before converting to internal numbering. |
| `baladin:network` | Use one connected network, one reference bus and at least one online generator. |
| `baladin:cost` | Specify an active-power polynomial of degree at most two per generator. |
| `baladin:angleLimits` | Check the [branch angle limits](#branch-angle-limits) on in-service lines. |
| `baladin:numerical` | Check bounds, initial voltages and the last printed iterations. The solve may stop before returning a result. |

## Branch angle limits

BALADIN supports the MVA rating `RATE_A`. It cannot enforce a limit such
as ±30° on the voltage angle difference across a branch. For each
in-service branch, `ANGMIN` and `ANGMAX` must both be zero, or `ANGMIN`
must be at most −360° and `ANGMAX` at least 360°.

If a branch needs a tighter angle limit, keep it in the case and use a
solver that supports it. Removing the limit changes the problem.

## The solver returns a false flag

Limit the nine-bus case to one iteration to inspect an intermediate point.

```matlab
opt = baladin_options('max_iter', 1, 'print_level', 0);
[results, flag] = run_distopf('case9', opt);
d = results.baladin;
disp(d.message)
fprintf('Passed %d | Converged %d | Iterations %d\n', flag, d.converged, d.iterations)
fprintf('KKT residual %.2E | mu %.2E | Violation %.2E p.u.\n', d.kkt, d.mu, d.viol)
history = array2table(d.history, 'VariableNames', d.history_columns);
```

If `flag` is false, leave this run out of cost comparisons. Inspect
`history` for each iteration and `d.checks` for the final violations.
If the residuals still decrease at the iteration limit, increase `max_iter`.
If they stagnate, check the [initial voltages and scaling](options.md).
If `d.converged` is true, inspect the [physical violations](results.md).

A numerical error can stop the solver before it returns a result.
In a [comparison](benchmarks.md#compare-with-mips), read `baladin_status`
and `baladin_message` for the reason.

## Comparison with MATPOWER

Check the network, costs, limits, initial point and stopping tolerances.
See the [test suite](testing.md) for a comparison with MIPS.
AC OPF is nonconvex. Compare feasibility and dispatch as well as cost.
