# Solver settings

Use [baladin_options](baladin_options.rst) to set individual parameters
by name or pass a scalar struct. Omitted fields take their default values.

## Compare two starts

```matlab
opt = baladin_options('print_level', 0);
[results, flag] = run_distopf('case9', opt);
assert(flag, results.baladin.message)
flat_iterations = results.baladin.iterations;

opt.start = 'case';
[results, flag] = run_distopf('case9', opt);
assert(flag, results.baladin.message)
[flat_iterations, results.baladin.iterations]
```

The `'flat'` start sets voltage magnitudes to 1 p.u. and angles to
zero. The `'case'` start uses the given voltages relative to the reference
angle. Both retain the initial generator dispatch. The solver restores
the reference angle on return.

An explicit [region count](partitions.md) selects `'case'` unless you
supply `opt.start`. Other calls default to `'flat'`. To reproduce the
[convergence table](convergence.md), pass the case name and region
count directly, for example `[results, flag] = run_distopf('case118', 5);`.

### Why two quiet runs can differ

`struct('print_level', 0)` changes only printing. The driver still chooses
the start and iteration limit from the inputs. The `baladin_options` helper
fills in every field, including `start = 'flat'` and `max_iter = 200`.

```matlab
a = struct('print_level', 0);
b = baladin_options('print_level', 0);
[ra, ok] = run_distopf('case1354pegase', 10, a);
assert(ok, ra.baladin.message)
[rb, ok] = run_distopf('case1354pegase', 10, b);
assert(ok, rb.baladin.message)
[ra.baladin.iterations, ra.baladin.max_iter]
[rb.baladin.iterations, rb.baladin.max_iter]
```

In our run, the first call used case voltages and 28 of 500 iterations.
The second used flat voltages and 33 of 200. Both passed. To repeat an
experiment, set `start` and `max_iter` explicitly in both calls.

## Stopping and feasibility

| Parameter | Default | Meaning |
| --- | ---: | --- |
| `tol` | `1.00E-06` | Tolerance $\epsilon$ on both $E^0$ and $\mu$, `1.00E-12 <= tol < 1` |
| `feasibility_tol` | `5.00E-05` | Maximum violation on the reconstructed network in p.u. |
| `max_iter` | `200` or `500` | Maximum number of BALADIN iterations |

If you omit `max_iter`, `run_distopf` allows 200 iterations up to 1,000
in-service buses and 500 above that. A full `baladin_options` struct
sets `max_iter = 200` unless you specify another value.
`results.baladin.max_iter` gives the limit used.

The [physical checks](results.md) apply independently of the scaled stopping test.

## Barrier, penalty and scaling

| Parameter | Default | Meaning |
| --- | ---: | --- |
| `mu0` | `0.1` | Initial barrier parameter $\mu_0$, strictly between 0 and 1 |
| `rho` | `1` | Proximal penalty $\rho$ in the decoupled subproblems |
| `boundary_weight` | `100` | Diagonal weight in $\Sigma_\ell$ for both components of shared voltages |
| `gmax` | `1` | Scaling threshold for the cost gradient and nonlinear constraint derivatives at initialization |

## Read the iteration log

Run this example from the folder containing `setup_baladin.m`.

```matlab
setup_baladin   % Run once per MATLAB session

opt = struct('print_level', 5);                  % Show every iteration
[results, flag] = run_distopf('case9', 2, opt);  % Solve case9 with two regions
assert(flag, results.baladin.message)            % Stop if the checks fail
```

Set `print_level` to `0` for a silent solve, `1` for the final summary
(default) or `5` for the iteration log and summary. The legacy `verbose`
values `0`, `1` and `2` select these levels, respectively. Timings vary by machine.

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

- `cost` is the total unscaled generation cost. `log(mu)` is the base-10 logarithm of the barrier parameter.
- `inf_pr` is the maximum absolute consensus residual. `inf_du` measures scaled stationarity, local feasibility and complementarity at the current barrier parameter. Their maximum gives $E^\mu$ (`barrier_kkt`). The `kkt` column gives $E^0$ with a zero complementarity target.
- `alpha_du` is the dual fraction $\beta^{\mathrm d}$ for the inequality multipliers. `alpha_pr` is the primal fraction $\beta^{\mathrm p}$ used for the remaining updates. Both are zero at the first evaluation.
- `max_local` is the largest regional SQP iteration count. In the first row each region takes three steps, giving `local_steps = 6` in the history.

All print levels retain the [iteration data](walkthrough.md) at full precision.

```matlab
d = results.baladin;
history = array2table(d.history, 'VariableNames', d.history_columns);
fprintf('Final cost %.5E | KKT residual %.2E\n', history.cost(end), history.kkt(end))
```
