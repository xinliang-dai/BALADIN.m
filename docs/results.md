# Read and check a solution

```matlab
[results, flag] = run_distopf('case9');
assert(flag, results.baladin.message)
```

`flag` is true when BALADIN converges and the reconstructed network passes
the feasibility checks. MATPOWER's `results.success` stores the same value.
If `flag` is false, inspect the [last iterate](troubleshooting.md).

## Dispatch, voltages and flows

The solution retains the input bus IDs and row order. `results.f` gives
the total generation cost, including constant terms. BALADIN prints costs
with five digits after the decimal point (`5.29669E+03`) and residuals
with two (`1.07E-07`). The stored numbers keep full precision.

```matlab
define_constants;
results.bus(:, [BUS_I VM VA])                  % p.u. and degrees
results.gen(:, [GEN_BUS PG QG VG])             % MW, MVAr and p.u.
results.branch(:, [F_BUS T_BUS PF QF PT QT])   % MW and MVAr
loss_MW = sum(results.branch(:, PF) + results.branch(:, PT))
printpf(rmfield(results, 'f'))
```

Both branch flows are positive into the line. Their active components
sum to the loss. Removing `f` in the call to `printpf` prints only the
physical tables. BALADIN.m clears previous OPF multipliers and prices
when reusing a solved case. Zero price columns are placeholders.

## Feasibility

```matlab
d = results.baladin;
fprintf('Converged %d | Iterations %d | Violation %.2E p.u.\n', ...
    d.converged, d.iterations, d.viol)
for name = string(fieldnames(d.checks))'
    fprintf('%-16s %.2E\n', name, d.checks.(name))
end
```

`d.converged` records the [BALADIN stopping test](algorithm.md).
It requires $E^0\leq\epsilon$ and $\mu\leq\epsilon$, where `opt.tol` sets $\epsilon$.
We then evaluate the AC equations and limits on the original network.

| Field under `results.baladin.checks` | Meaning | Unit |
| --- | --- | --- |
| `balance_pu` | Largest complex bus injection mismatch | p.u. |
| `consensus_pu` | Largest voltage difference between a copy and its owner | p.u. |
| `voltage_pu` | Largest voltage magnitude limit violation | p.u. |
| `generation_mva` | Larger of the individual active and reactive limit violations | MW or MVAr |
| `flow_mva` | Largest apparent power excess at either branch end | MVA |
| `angle_deg` | Largest branch angle limit violation | degrees |

We divide the generator and branch violations by `baseMVA`. The maximum
of the first five checks gives `d.viol`. It must be at most `5.00E-05` p.u.
by default. The angle tolerance is `5.00E-05` degrees. The cost and all checks
must be finite.

The [iteration log](options.md) reports the largest real or imaginary
consensus residual. `consensus_pu` measures the complex voltage difference
in magnitude.

## Computing times

Use `results.baladin.et.wall` for the elapsed time of a call to
`run_distopf`. This release solves the regions one at a time.
Section V-A of the [paper](citation.md) describes the parallel
implementation used for its timings, with CasADi and MA57.

```matlab
t = results.baladin.et;
serial_s = t.local_total + t.global_total;          % results.et
parallel_est_s = sum(max(t.local, [], 1) + t.global);
wall_s = t.wall;
```

Each column of `t.local` contains the regional times for one iteration,
including condensing and step recovery. `t.global` records the coordination
time, which is zero at the final evaluation.

`t.parallel_estimate` uses measurements from the serial run. At each
iteration it adds the slowest regional time to the coordination time.
It assumes one worker per region and excludes communication,
synchronization and startup.

`t.loop` measures the iteration loop including logging. `t.wall` measures
the full solve from case loading through reconstruction and feasibility checks.

In the [six examples](examples.md#iterations-and-computing-times), **Serial**
and **Parallel est.** both exclude setup and result processing. **MIPS OPF**
includes both. It is the time MATPOWER returns in `ref.et` for
`ref = runopf(mpc, mp)`, before the toolbox checks the network.
Dividing these times would give a misleading speed comparison.

To compare elapsed times on your machine, use the same starting point
and time each complete solver call with `tic` and `toc`. Turn off printing,
repeat each run and compare only solutions that passed the checks.
