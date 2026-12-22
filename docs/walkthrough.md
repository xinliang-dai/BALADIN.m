# Step through the nine-bus model

`test_9_rec.m` splits MATPOWER `case9` into two regions, solves the
rectangular AC OPF with BALADIN and compares the solution with centralized
MIPS. Run the sections in order in the MATLAB editor, or run the full
script from the project root.

```matlab
run('src/example/rectangular/test_9_rec.m')
```

The script leaves the class folders on the MATLAB path and the regional
models and iteration log in the workspace. See the
[regional formulation](formulation.md) for the network diagram, row
indices and consensus signs.

| Where to pause | What to inspect in MATLAB | Expected for case9 |
| --- | --- | --- |
| After splitting | `mpcs.conn_info` | Tie lines 6 → 7 and 9 → 4 |
| After building the model | `mpcs.global_info.id_copy_bus{1}` | Copies of buses 7 and 9 in region 1 |
| After assembling the matrices | `size(A)` | 8 consensus equations in 32 regional variables |
| After coordination | `[logg.mu, logg.kkt, logg.primal_residual]` | One row per BALADIN iteration |
| After the MIPS check | `[cost_error, state_error]` | Cost gap ≈ 4.26E-05 and maximum state error ≈ 5.89E-06 p.u. at `tol = 1.00E-08` |

## Inspect the case before splitting

`MatPowerCasefile` is a MATLAB value class. Assign the result of each
update to a variable. Here `flat` has unit voltages and `mpc` retains
the original case.

```matlab
% Run from the project root.
setup_baladin
mpc = MatPowerCasefile('case9');
flat = mpc.flat_start('unit');
Ybus = flat.create_admittance_matrix();
solved = flat.run_power_flow(mpoption('verbose',0,'out.all',0));
assert(solved.result.success)
[va, vm, p, q] = solved.extract_results('PF');
V = vm .* exp(1j*va);
balance_pu = norm(V .* conj(Ybus*V) - complex(p,q), inf);
fprintf('Power mismatch %.2E p.u.\n', balance_pu)
help MatPowerCasefile.external_to_internal
```

MATPOWER stores angles in degrees and power in MW and MVAr.
`extract_results` uses radians for angles and per unit for voltage
magnitudes and power. With `'PF'`, `p` and `q` are net bus injections
(online generation minus demand). With `'OPF'`, they are individual
generator outputs.

| Operation | What it preserves or changes |
| --- | --- |
| `MatPowerCasefile('case9')` | Applies MATPOWER's in-service filtering and internal numbering |
| `MatPowerCasefile(loadcase('case9'))` | Keeps all input rows and IDs, including offline units |
| `assign_bus_area` | A label vector or case CSV preserves bus order. A two-column table or MAT-file groups and renumbers buses by region. |
| `flat_start` | `'unit'` keeps the input dispatch. The default uses the midpoints of the voltage and reactive power limits. If either reactive limit is infinite, it clips the initial `QG` to any finite bound. |
| `external_to_internal` | Renumbers buses in row order and records parent IDs. Request `[ids, local]` or `[ids, inverse, local]`. |
| `internal_to_external` | Restores bus IDs and generator and branch references in the current row order |
| `relax_angle_limit` | Sets a **voltage magnitude** band. Use `remove_angle_limit` to disable branch angle limits. |

## Trace a tie line through the regional cases

`splitMPC` uses MATPOWER internal numbering. Call `split_mpc` after
assigning areas and after each change to the partition or network.

```matlab
setup_baladin
net = splitMPC('case9');
net = net.assign_bus_area([1 2 1 1 1 1 2 2 2]);
net = net.split_mpc();
[net.global_info.id_conn, net.conn_info]   % branch row, regions, buses
local = net.mpc_local(1);
local.i2e'                               % [1 3 4 5 6 7 9]
assert(net.e2i{1}(9) == 7 && local.i2e(7) == 9)
```

In region 1, the first five rows represent core buses. The last two
copy buses 7 and 9. On tie line 9 → 4, local rows 7 and 3 give the two
terminal voltages. Region 2 owns bus 9 and copies bus 4. On line 6 → 7,
region 1 copies bus 7 and region 2 copies bus 6. Only the owner enforces
power balance at each bus.

Each tie line here contributes four consensus equations, one for each
real and imaginary voltage component at each end. Parallel circuits
share the same copies and consensus equations but have separate flows.

| Lookup | Meaning |
| --- | --- |
| `net.global_info.id_core_bus{i}` | Parent bus rows owned by region `i` |
| `net.global_info.id_copy_bus{i}` | Distinct neighboring bus rows copied into region `i` |
| `net.mpc_local(i).i2e(j)` and `net.e2i{i}(k)` | Local row `j` to parent row `k` and back |
| `net.global_info.id_gen{i}` | Parent generator rows in local order, including separate units at one bus |
| `net.global_info.id_branch{i}` | Parent branch rows in local order, internal lines first and tie lines last |
| `net.global_info.id_conn(t)` | Parent branch row for tie `t` in `net.conn_info`, distinguishing parallel circuits |

For nonconsecutive bus IDs, keep `internal = ext2int(raw)`.
`internal.order.bus.i2e(k)` gives the original ID for parent row `k`.
Sorting by area adds another permutation.

Export region 1 with `net.save_local_mpc('region1.mat', 1)`. The default
is region 2. A regional case may lack a reference bus or generators
needed for a stand-alone power flow.

## Inspect the regional OPF before solving

From the project root, build the constraints and derivatives of
`test_9_rec.m` without starting BALADIN. This example calls the model
functions directly, so it adds the two folders that `run_distopf`
normally adds during a solve.

```matlab
setup_baladin
opf = fullfile(pwd,'src','app','create_OPF');
addpath(opf,fullfile(opf,'rectangular'))
mpcs = splitMPC('case9');
mpcs = mpcs.assign_bus_area([1 2 1 1 1 1 2 2 2]);
mpcs = mpcs.split_mpc();
problem = parseDistProblem(mpcs,100);
[fi,con,lbx,ubx,x0,lbc,ubc,AA,b,sigma,lam0,entries,sens] = ...
    problem.create_distributed_opf('rectangular');

A = horzcat(AA{:});
assert(norm(A*vertcat(x0{:})-b,inf) < 1.00E-12)
i = 1;
x = x0{i};
lam = zeros(size(lbc{i}));
[g,J,H] = sens{i}(x,lam);
size(J)                          % 30 rows, 18 columns
bounds = full([lbc{i}, con{i}(x), ubc{i}]);    % lower bound, value, upper bound
fprintf('%10.2E %10.2E %10.2E\n', bounds.')
```

The MATLAB state `x = [U; W; Pg; Qg]` corresponds to
$x_\ell=(u_\ell,w_\ell,p_\ell^g,q_\ell^g)$ in the [formulation](formulation.md#state-and-objective).
The four vectors in `entries{i}` index these blocks. Region 1 has seven
complex voltages (five core buses and two copies) and two generators.
The state bounds `lbx` and `ubx` are in per unit.
`x(entries{1}{3}) * mpcs.baseMVA` gives the active generation in MW
used by `fi{1}`.

| Rows of `con{1}(x)` and `J` | Quantity in the nine-bus example |
| --- | --- |
| 1–7 | Squared voltage magnitudes `U.^2 + W.^2` at core buses and copies |
| 8–13 and 14–19 | Squared apparent power minus squared rating in per unit, first at the six from ends and then at the six to ends |
| 20–24 and 25–29 | Active and reactive power balance at the five core buses, computed as network injection plus demand minus generation |
| 30 | Imaginary voltage at the reference bus, fixed at zero |

Here `g` is the cost gradient, `J` is the Jacobian of all rows of
`con{i}` and `H` is the Hessian of `fi{i}(x) + lam' * con{i}(x)`.
The multipliers `lam` follow the rows above. Setting them to zero gives
the cost Hessian.

In the [coordination step](algorithm.md), `sens_local(i).Je` and
`sens_local(i).Ji` give the equality and inequality Jacobians $J_\ell$
and $R_\ell$ after scaling and splitting bounds. The paper's $H_\ell$
also includes the curvature from eliminating the slack steps.

`lam0` initializes the eight consensus multipliers $\lambda$ for `A*xopt = b`. Each row
subtracts a voltage copy from its owner. The entries of `sigma{i}` form the diagonal of $\Sigma_\ell$.
Both components of each shared voltage have weight 100.

To inspect the same model as one object, use
`model = problem.create_distributed_opf('rectangular')`. Examine
`model.Nxi`, `model.y0`, `model.Ai` and `model.sens`. See
`parseDistProblem` and `create_local_opf_rec` for indexing and units.

## Follow one BALADIN iteration

Run `test_9_rec.m` to restore the original workspace after the model
checks. The call to `initialALADIN` rebuilds the scaled regional models
without repeating the optimization.

```matlab
run('src/example/rectangular/test_9_rec.m')
solver = initialALADIN(local_funs,x0,AA,b,sigma,option);
nlp = solver.decoupled_nlp;
[[nlp.Nxi]' [nlp.Niq]' [nlp.Neq]']    % [18 34 11; 14 26 8]

k = 1;
fprintf('inf_pr %.2E\n', norm(A*logg.X(:,k)-b,inf))
logg.iter_local(:,k)                  % SQP steps in each region
assert(isequal(logg.Y(:,k),logg.Z(:,k+1)))
assert(isequal(xopt,logg.X(:,end)))
```

Region 1 has 18 state variables. `build_barrier_functions` adds one
positive slack per finite inequality side. Two generators contribute
8 bounds on active and reactive power, seven voltage magnitudes add
14 bounds and six rated lines add 12 terminal limits. This gives
34 slacks. The 10 power balances and reference condition give 11 equalities.

| Where to pause in `run_distributed_algorithm` | What to inspect |
| --- | --- |
| After `solve_NLP` | `zi{i}` is the starting point and proximal center. Column `k` of `logg.X` stacks the local solutions `xi{i}`. |
| After `check_termination_condition` | `logg.barrier_kkt(k)` gives $E^\mu$ and controls the barrier update. Convergence requires both `logg.kkt(k)` and `logg.mu(k)` to be at most `option.tol`. |
| After `condensing_derivatives` | `sens_local(i)` stores the regional linear system solutions. `sens(i).Bbar` stores $W_\ell$. The coordinator combines `sens(i).hbar` with the consensus mismatch. |
| After the Schur complement solve | `dlam` has one entry per consensus equation. `localDerivative` uses these eight increments to recover `dxi`, `dsi`, `dlam_eq` and `dlam_iq`. |
| After step selection | `fraction2boundary` limits the regional steps. The solver takes the minimum across regions separately for the primal and dual step lengths. |

`logg.mu(k)` records the barrier parameter at evaluation. For `k > 1`,
if `barrier_kkt <= 10*mu`, the next target is
`max(tol/100, min(mu/5, mu^1.5))`. At convergence or the iteration
limit, the solver skips coordination, so the final columns of `Y` and
`X` coincide. See the [BALADIN iteration](algorithm.md) for the
residuals and Schur complement derivation.

## Plot the iteration log

Use the log and MIPS reference from `test_9_rec.m`.

```matlab
logg.plot_iter_info()
logg.plot_distance(xref, fref, Inf)
```

The first plot shows the regional and coordinated steps and stopping
residuals. The second gives the maximum state error relative to MIPS,
including the voltage copies. Call `logg.plot_distance(xref)` for the
2-norm without the cost panel.

## Inspect a large partition without solving the OPF

In `case1888rte`, the bus IDs are nonconsecutive and unsorted. The CSV
labels follow the **input bus rows**. MATPOWER retains all 1,888 rows
in this case, so the labels also match the internal bus order.

```matlab
setup_baladin
rte = MatPowerCasefile('case1888rte');
rte = rte.assign_bus_area('case1888rte.csv',20);
net = splitMPC(rte);
net = net.split_mpc();
assert(net.Nregion == 20 && net.Nconn == 165)
net.conn_info(1:5,:)   % from region, to region, from bus, to bus
```

When `ext2int` removes buses, read the labels in input order and select
the in-service rows, as `run_distopf` does for saved partitions.

```matlab
setup_baladin
raw = loadcase('case1354pegase');
labels = MatPowerCasefile.read_partition('case1354pegase', size(raw.bus,1), 10);
internal = ext2int(raw);
pegase = MatPowerCasefile(internal);
pegase = pegase.assign_bus_area(labels(internal.order.bus.status.on));
```
