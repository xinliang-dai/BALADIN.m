# One BALADIN iteration

Barrier ALADIN (BALADIN) alternates between a decoupled step and a
coordination step. In the [nine-bus model](formulation.md), the two regions
have 32 state variables. Regional elimination reduces the coordination
problem to a Schur complement system for eight multiplier increments,
one per voltage consensus equation.

The driver solves the regional problems sequentially in one MATLAB
process. `AlgOption.serial` selects analytical derivatives, sequential
quadratic programming (SQP) and MATLAB backslash for linear systems.

## Read the three points in the log

One column $k$ records one BALADIN iteration. Several iterations can
share the same barrier parameter $\mu_\nu$. The paper uses $\nu$ to
count barrier updates. Run the example from the project root or start
at `k = 1` if the variables are already in the workspace.

```matlab
run('src/example/rectangular/test_9_rec.m')
k = 1;
r = A*logg.X(:, k) - b;
fprintf('Real %.2E | Imaginary %.2E | Maximum %.2E p.u.\n', r(6), r(8), norm(r,inf))
logg.iter_local(:, k)
```

| Column at iteration `k` | Role in `run_distributed_algorithm` |
| --- | --- |
| `logg.Z(:,k)` | Regional starting points and centers of the local penalties |
| `logg.X(:,k)` | Local solutions used for the stopping test |
| `logg.Y(:,k)` | Coordinated points passed to `Z(:,k+1)` if another iteration follows |

All voltage copies agree at the flat start. After three SQP steps in
each region, the real and imaginary voltage mismatches at bus 4 are
approximately `-4.92E-03` and `-5.09E-02` p.u., respectively. The imaginary
component has the largest absolute mismatch in the network.

## 1. Solve the decoupled barrier problems

Let $c_\ell^{\mathrm E}(x_\ell)=0$ and $c_\ell^{\mathrm I}(x_\ell)\leq 0$ denote the local
equalities and one-sided inequalities. `build_barrier_functions` introduces
one positive slack per finite inequality bound. Distinct lower and upper
bounds on $u_i^2+w_i^2$ thus require two slacks.

For the decoupled step in (5), let $z_\ell$ be the proximal center,
$\lambda$ the consensus multiplier and $\mu$ the barrier parameter.
We use the scaled regional cost $\tilde f_\ell=D_f f_\ell$ in the
barrier objective (12).

$$
f_\ell^\mu(x_\ell,s_\ell)
=\tilde f_\ell(x_\ell)-\mu\sum_j\ln s_\ell^{(j)}.
$$

Each region solves

$$
\min_{x_\ell,s_\ell}\;
f_\ell^\mu(x_\ell,s_\ell)
+\lambda^\top A_\ell x_\ell
+\frac{\rho}{2}(x_\ell-z_\ell)^\top\Sigma_\ell(x_\ell-z_\ell)
$$

$$
c_\ell^{\mathrm E}(x_\ell)=0,\qquad
c_\ell^{\mathrm I}(x_\ell)+s_\ell=0,\qquad s_\ell>0.
$$

`initialALADIN` sets the same $D_f$ for all regions. Each nonlinear row
and its bounds share a row-specific scale. The threshold `gmax` controls
both scales. Reported costs retain their original units.

The diagonal entries of $\Sigma_\ell$ equal `boundary_weight` for both
voltage components of shared buses, including copies, and one elsewhere.
The penalty parameter $\rho$ is fixed. See [solver settings](options.md).

`solve_nlp_sqp` computes an approximate local solution. When $\mu<0.01$
and the shared multiplier vector is nonzero, the serial solver skips
local Newton steps and evaluates derivatives at the incoming point.
Coordination can therefore proceed with `max_local` equal to zero.

## 2. Decide whether to stop or lower the barrier

The scaled Karush–Kuhn–Tucker (KKT) residuals in (14)–(15) combine
regional optimality and voltage consensus.

| Paper | MATLAB | Meaning |
| --- | --- | --- |
| $s_\ell,\kappa_\ell$ | `si{i}`, `lam_iq{i}` | Positive slacks and inequality multipliers |
| $\gamma_\ell,\lambda$ | `lam_eq{i}`, `lam_cons` | Local equality and consensus multipliers |
| $R_\ell,J_\ell$ | `sens_local(i).Ji`, `sens_local(i).Je` | Inequality and equality Jacobians |
| $E_\ell^\mu,E_\ell^0$ | `sens_local(i).error`, `sens_local(i).error_0` | Regional KKT residuals |
| $r=\sum_\ell A_\ell x_\ell-b$ | `consensus_res` | Signed consensus mismatch |

`solve_nlp_sqp` takes the maximum of the stationarity, local feasibility
and complementarity residuals. It excludes the proximal term from
stationarity and divides by $s_\ell^d$ (`sd`). The serial solver uses
$s_\ell^c=1$ for complementarity.
The complementarity targets are $\mu$ for $E_\ell^\mu$ and zero for $E_\ell^0$.
`check_termination_condition` combines them with the consensus mismatch.

$$
E^\mu=\max\left\{\max_{\ell\in\mathcal R}E_\ell^\mu,\;\|r\|_\infty\right\}.
$$

Setting the target to zero at the same point gives $E^0$.

| Log field | Serial decision |
| --- | --- |
| `barrier_kkt` | Reduce the barrier for $k>1$ if $E^\mu\leq\eta^-\mu$, with $\eta^-=10$. |
| `kkt` | Stop when $E^0\leq\epsilon$ and $\mu\leq\epsilon$, with $\epsilon$ given by `tol`. |

At convergence or the iteration limit, the solver returns the evaluated
point without further coordination. `run_distopf` also checks
[physical feasibility](results.md) before reporting success.

The first coordination step retains the initial target. When the barrier
reduction test holds, the serial solver sets the next target to

$$
\mu_+ = \max\left(\frac{\epsilon}{100},
                    \min\left(\frac{\mu}{5},\mu^{1.5}\right)\right).
$$

Otherwise, $\mu_+=\mu$. In this example the first three entries of
`logg.mu` are 0.1, 0.1 and 0.02.

## 3. Eliminate the local variables

Let $\mathcal L_\ell$ denote the local Lagrangian of the scaled problem,
excluding the consensus and proximal terms. Its stationarity residual
including the consensus multiplier is

$$
L_{x,\ell}=\nabla\tilde f_\ell+R_\ell^\top\kappa_\ell+
J_\ell^\top\gamma_\ell+A_\ell^\top\lambda.
$$

Set $\mathcal S_\ell=\operatorname{diag}(s_\ell)$ and
$\mathcal K_\ell=\operatorname{diag}(\kappa_\ell)$. Eliminating
$\Delta s_\ell$ and $\Delta\kappa_\ell$ from the Newton system gives
the local blocks in (20). We use the updated target $\mu_+$.

$$
H_\ell=\nabla^2_{xx}\mathcal L_\ell+
R_\ell^\top\mathcal S_\ell^{-1}\mathcal K_\ell R_\ell,
\qquad
g_\ell=L_{x,\ell}+R_\ell^\top\mathcal S_\ell^{-1}
(\mathcal K_\ell c_\ell^{\mathrm I}+\mu_+\mathbf{1}).
$$

The local primal-dual system in (22)–(23) uses

$$
\bar H_\ell =
\begin{bmatrix} H_\ell & J_\ell^\top \\ J_\ell & 0 \end{bmatrix},
\qquad
\bar g_\ell =
\begin{bmatrix}g_\ell\\c_\ell^{\mathrm E}\end{bmatrix},
\qquad
\bar A_\ell=[A_\ell\ 0].
$$

In `condensing_derivatives`, `Hbar` is $\bar H_\ell$ and `gx` is
$\bar g_\ell$ after including the target $\mu_+$.
A single solve with multiple right-hand sides gives
the two responses needed for coordination and recovery.

$$
\bar H_\ell v_\ell=\bar g_\ell,\qquad
\bar H_\ell T_\ell=\bar A_\ell^\top.
$$

`localDerivative.solve_scaled` equilibrates the systems and applies
MATLAB backslash. `invHbar_g` and `invHbar_Abar` store the two responses,
respectively. Each region solves only for columns corresponding to
incident consensus rows.

| Region | States | Equalities | Slacks eliminated | Rows in $\bar H_\ell$ |
| --- | ---: | ---: | ---: | ---: |
| 1 | 18 | 11 | 34 | 29 |
| 2 | 14 | 8 | 26 | 22 |

## 4. Solve the shared system and recover a step

Each region forms the dual Hessian $W_\ell$ and dual gradient $h_\ell$
in (6). The coordinator solves (7) for the consensus multiplier step.

$$
W_\ell=-\bar A_\ell T_\ell,\qquad
h_\ell=A_\ell x_\ell-\bar A_\ell v_\ell.
$$

$$
W=\sum_{\ell\in\mathcal R}W_\ell,\qquad
h=\sum_{\ell\in\mathcal R}h_\ell-b,\qquad W\Delta\lambda=-h.
$$

`sens(i).Bbar` stores $W_\ell$. The term $A_\ell x_\ell$ already enters
`consensus_res`, so `sens(i).hbar` contains only $-\bar A_\ell v_\ell$.
The assembled `Bbar` and `hbar` are $W$ and $h$. Thus
`dlam = localDerivative.solve_scaled(-Bbar, hbar)` solves the same system.

For recovery, `recovery_from_dual_condensed` uses the local block row
of (22). The response $v_\ell$ already includes the solve with $\bar H_\ell$.

$$
\Delta\bar x_\ell =
\begin{bmatrix}\Delta x_\ell\\\Delta\gamma_\ell\end{bmatrix}
= -v_\ell-T_\ell\Delta\lambda.
$$

$$
\Delta s_\ell=-c_\ell^{\mathrm I}-s_\ell-R_\ell\Delta x_\ell,\qquad
\Delta\kappa_\ell=-\kappa_\ell+\mathcal S_\ell^{-1}
(\mu_+\mathbf{1}-\mathcal K_\ell\Delta s_\ell).
$$

A full step satisfies $A(x+\Delta x)=b$ to the accuracy of the linear
solve. The nonlinear AC equations require reevaluation.

## 5. Apply the fraction-to-the-boundary rule

`fraction2boundary` computes the local fractions in (9) with
$\tau=\max(0.995,1-\mu_+)$. The serial solver takes the minimum
over all regions for each fraction.

$$
\beta^{\mathrm p}=\min_\ell\beta_\ell^{\mathrm p},\qquad
\beta^{\mathrm d}=\min_\ell\beta_\ell^{\mathrm d}.
$$

`alphap` ($\beta^{\mathrm p}$) scales the steps in $x,s,\gamma,\lambda$.
`alphad` ($\beta^{\mathrm d}$) scales the step in $\kappa$.
The new center is $z^+=x+\beta^{\mathrm p}\Delta x$, with consensus
mismatch $(1-\beta^{\mathrm p})r$.
`logg.alpha` records the incoming fractions in the order
$[\beta^{\mathrm d},\beta^{\mathrm p}]$. The following check includes
full and damped steps.

```matlab
k = 1:(size(logg.X, 2) - 1);
beta_p = logg.alpha(k+1, 2)';
before = A*logg.X(:, k) - b;
after = A*logg.Y(:, k) - b;
err = after - before .* (1 - beta_p);
assert(max(abs(err(:))) < 1.00E-09)
assert(isequal(logg.Y(:, k), logg.Z(:, k+1)))
assert(isequal(logg.X(:, end), xopt))
```

`check_coordination` in `test_baladin.m` checks the recovered directions
against the full Newton equations before damping. The
[class walkthrough](walkthrough.md) identifies the solver breakpoints.

## Connection to the paper

Section III of the [paper](formulation.md#connection-to-the-paper)
presents Algorithm 1. The serial implementation makes the following choices.

- The stopping test in (16) uses $E^0\leq\epsilon$. The code also checks $\mu\leq\epsilon$.
- The first coordination step keeps $\mu_0$. Later steps select the next target before condensing, with a floor of $\epsilon/100$ instead of $\epsilon/10$ in (18).
- Equation (10) assigns $\beta^{\mathrm p}$ to $\kappa$ and $\beta^{\mathrm d}$ to $\lambda$. The serial code applies $\beta^{\mathrm d}$ to $\kappa$ and $\beta^{\mathrm p}$ to $\lambda$.

The serial solver omits parallel communication, the inertia correction
of Algorithm 2 and the globalization strategy of Algorithm 3.
