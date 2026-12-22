# Regional AC optimal power flow

We denote the sets of buses, lines and regions by $\mathcal N$,
$\mathcal L$ and $\mathcal R$. Each region $\ell\in\mathcal R$ has core
buses and copies of neighboring buses. Its local bus set is
$\mathcal N_\ell=\mathcal N_\ell^{\mathrm{core}}\cup\mathcal N_\ell^{\mathrm{copy}}$.
The local lines $\mathcal L_\ell$ include the tie lines incident on the region.

The default `case9` partition has two regions and two tie lines with four
distinct terminal buses. Each region represents all four terminal voltages.
Equating their real and imaginary components gives eight scalar consensus
equations.

![Case9 with branches 6 to 7 and 9 to 4 crossing the two regions. Region 1 owns bus 4 and region 2 copies its voltage.](figures/case9-partition.svg)

*The numbered circles are physical buses. Dashed arrows follow MATPOWER's
branch ordering. Actual power can flow in either direction.*

## Follow bus 4 across branch 9

Region 1 owns bus 4 and region 2 owns bus 9. Each region enforces power
balance at its terminal and copies the opposite terminal voltage to
compute the current on branch 9.

Run the example from the project root. The remaining examples use the
regional models, matrices and iteration log from this MATLAB workspace.

```matlab
run('src/example/rectangular/test_9_rec.m')
[mpcs.global_info.id_conn, mpcs.conn_info]
mpcs.mpc_local(1).i2e'
mpcs.mpc_local(2).i2e'
```

Each row of the first matrix identifies a parent branch, its two regions
and its terminal buses. The `i2e` vectors map local bus rows to parent
rows, which coincide with the original bus IDs in `case9`.

`MatPowerCasefile` loads the internal case. The vector supplied to
`assign_bus_area` specifies the owner of each bus. `splitMPC.split_mpc`
orders the core buses first, followed by the copies.

| Region | Core buses in local order | Copy buses in local order | Generator buses | State length |
| --- | --- | --- | --- | ---: |
| 1 | 1, 3, **4**, 5, 6 | 7, 9 | 1, 3 | 18 |
| 2 | 2, 7, 8, 9 | **4**, 6 | 2 | 14 |

Branch 9 connects bus 9 to bus 4. It appears as local branch 6 in
region 1 (row 7 to row 3) and local branch 5 in region 2 (row 4 to row 5).

## State and objective

`problem.create_distributed_opf('rectangular')` constructs the
regional costs, constraints, derivatives and consensus matrices. The
[class walkthrough](walkthrough.md) gives the full MATLAB call.

At bus $i$, the complex voltage is $V_i=u_i+\mathrm{j}w_i$.
For region $\ell$, `create_local_opf_rec` stacks the voltages at all
local buses and the outputs of generators at core buses.

$$
x_\ell=(u_\ell,w_\ell,p^g_\ell,q^g_\ell).
$$

| Paper | MATLAB block | Quantity in per unit |
| --- | --- | --- |
| $u_\ell,w_\ell$ | `U`, `W` | Real and imaginary voltage components at core and copy buses |
| $p^g_\ell,q^g_\ell$ | `Pg`, `Qg` | Active and reactive power of each generator at a core bus |

The paper aggregates generation by bus. MATLAB keeps one pair of
variables per generator and sums their injections at each core bus.

The four vectors in `entries{ell}` index the state blocks. In region 1,
seven complex voltages and two pairs of generator outputs give
$2(7)+2(2)=18$ real variables.

The regional cost `fi{ell}` converts per-unit active power to MW using
the system base $M$ (`mpc.baseMVA`). For generator set $\mathcal G_\ell$
and coefficients from `gencost`, the objective is

$$
\min_x \sum_\ell f_\ell(x_\ell), \qquad
f_\ell(x_\ell) = \sum_{r\in\mathcal G_\ell}
\left[a_{r,2}(M p_r^g)^2+a_{r,1} M p_r^g+a_{r,0}\right].
$$

Generators at the same bus retain separate costs. Missing coefficients
in linear and constant costs are zero. Reported costs include all
constant terms.

## Local physics

Let $Y=G+\mathrm{j}B$ denote the regional bus admittance matrix and
$p^l,q^l$ the active and reactive loads in per unit. The matrix $C_g$
maps generator outputs to buses. With $\odot$ denoting elementwise
multiplication, the complex power mismatch is

$$
m = V\odot\overline{Y V} + p^l+\mathrm{j}q^l - C_g(p^g+\mathrm{j}q^g).
$$

At each core bus, $V_i\overline{(YV)_i}=p_i^{\mathrm{inj}}+\mathrm{j}q_i^{\mathrm{inj}}$.
Each region enforces $m_i=0$ at these buses. `con{ell}` lists
the real parts of these rows of $m$ followed by the imaginary parts.
Copies enter the current calculation without additional balance equations.
The reference bus satisfies $w_{\mathrm{ref}}=0$ in the rotated voltage frame.

| Quantity | Constraints in rectangular coordinates |
| --- | --- |
| Voltage magnitude | $\underline{v}_i^2\leq u_i^2+w_i^2\leq\overline{v}_i^2$. MATLAB applies distinct lower and upper bounds to both core and copy buses. Only the core bus enforces a fixed magnitude. |
| Active and reactive generation | Per-unit bounds on $p_r^g$ and $q_r^g$ for each generator $r$. |
| Rated branch | $p_{ij}^2+q_{ij}^2\leq\overline{s}_{ij}^2$ at each end. |
| Branch angle difference | The serial driver rejects active angle limits before constructing the model. |

For branch 9, `RATE_A` is 250 MVA on a 100 MVA base. Each region evaluates
$|S_f|^2-6.25$ and $|S_t|^2-6.25$ with local voltages and an upper bound
of zero. Here $S_f$ and $S_t$ denote the complex powers at the two ends. These constraints occupy rows 13 and 19 in `con{1}` and 11 and
16 in `con{2}`.

### Equal copies can still violate power balance

Before scaling and adding slacks, rows 3, 22 and 27 in region 1 give the
squared voltage magnitude and the active and reactive power mismatches
at bus 4. The following code evaluates these rows at the flat start.

```matlab
c1 = con{1}(x0{1});
fprintf('Squared voltage %.2E | P mismatch %.2E | Q mismatch %.2E\n', full(c1([3 22 27])))
xflat = vertcat(x0{:});
fprintf('Consensus residual %.2E p.u.\n', norm(A*xflat - b, inf))
```

The squared voltage is `1.00E+00` and the consensus residual is `0.00E+00`.
The active power mismatch is near zero. Line charging produces a reactive
power mismatch of `-1.67E-01` p.u.

## Where the eight consensus rows come from

The affine consensus constraint in (4b) has $N^\lambda=8$ rows for `case9`.
`create_local_consensus_matrix` assigns two rows to each distinct copy.
Parallel circuits sharing a copy reuse its rows. Each row computes
**owner minus copy** independently of branch orientation.

$$
\sum_{\ell\in\mathcal R} A_\ell x_\ell = b, \qquad
A = [A_1\ A_2], \qquad b=0.
$$

`AA{1}` has 18 columns and `AA{2}` has 14. In the stacked state, the
second region starts at column 19. Bus 4 is local row 3 in region 1 and
local row 5 in region 2.

| Component of bus 4 | Owner column in `x` | Copy column in `x` | Row of `A` |
| --- | ---: | ---: | ---: |
| Real, $u_4$ | 3 | 18 + 5 = 23 | 6 |
| Imaginary, $w_4$ | 7 + 3 = 10 | 18 + 6 + 5 = 29 | 8 |

Increasing the copied real component by 0.01 p.u. changes only row 6.

```matlab
full(A([6 8], [3 10 23 29]))
trial = xflat;
trial(23) = trial(23) + 0.01;
mismatch = A*trial - b;
assert(isequal(find(abs(mismatch) > 1.00E-12), 6))
assert(abs(mismatch(6) + 0.01) < 1.00E-12)
```

The selected rows are `[1 0 -1 0]` and `[0 1 0 -1]`. The
[BALADIN iteration](algorithm.md) uses all eight signed mismatches
to coordinate the regions.

## Return one physical solution

`solution_back_to_mpc` takes the voltage at bus 4 from its owner and
computes each physical branch flow once. Both terminal powers denote
injections into the branch. Their active components sum to the loss.

```matlab
define_constants;
V4 = complex(xopt(3), xopt(10));
V4copy = complex(xopt(23), xopt(29));
assert(abs(V4 - V4copy) < option.tol)
[abs(V4), angle(V4)*180/pi, bus(4, VM), bus(4, VA)]
branch(9, [PF PT])
loss_MW = branch(9, PF) + branch(9, PT)
```

The voltage at bus 4 is approximately **1.0942 p.u. at −2.4629°**.
The terminal injections into branch 9 are approximately −54.283 MW
at bus 9 (from) and +54.578 MW at bus 4 (to). Power flows from bus 4
to bus 9 with a loss of **0.295 MW**.

The class example uses internal rows, a zero reference angle and
`tol = 1.00E-08` for comparison with MIPS. The default is `1.00E-06`.
`run_distopf` restores the original bus IDs, row order and reference
angle, performs [independent network checks](results.md) and returns
one row per input bus.

## Connection to the paper

Xinliang Dai, Yuning Jiang, Yi Guo, Colin N. Jones, Moritz Diehl and
Veit Hagenmeyer, [Distributed AC Optimal Power Flow: A Scalable Solution
for Large-Scale Problems](https://arxiv.org/abs/2503.24086), Section II, equations (1) and (4).
The paper's Figure 1 illustrates decomposition on 57 buses. The diagram
here is drawn from MATPOWER `case9` and the assignment in `test_9_rec.m`.
The serial implementation uses a variable pair per generator and omits
the active angle bounds of equation (1e).
