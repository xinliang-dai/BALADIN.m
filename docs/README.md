# BALADIN.m documentation

Start with the [nine-bus case](index.md). Edit the MATLAB help blocks for
function syntax and the Markdown pages for the model and examples.
[MATPOWER's documentation](https://matpower.org/doc/howto/builddocs.html)
uses the same Sphinx MATLAB domain.

## Build and check the website

Only the documentation build requires Python. We tested Python 3.12.
From the project root, install the documentation packages once.

```sh
python3 -m venv .venv-docs
.venv-docs/bin/python -m pip install -r docs/requirements.txt
```

After each edit, run this command.

```sh
.venv-docs/bin/python docs/check_guide.py
```

The [checker](check_guide.py) rebuilds with Sphinx warnings treated as
errors. It checks that the README and the [six examples](examples.md)
agree on costs, violations, iterations and times. It also checks local
links, compares the 29 CSV downloads and the line-limit script with
their sources, and recounts the published results.
It runs offline. Run the [MATLAB tests](testing.md) separately to check
the solver.

Open `docs/_build/html/index.html` in this checkout. Rebuild after editing
MATLAB help. [conf.py](conf.py) copies the driver, options and test function
into `_build/matlab/`. Keep the `% ::` line for formatting MATLAB examples.
The equations render offline in MathML. The [diagram](figures/case9-partition.svg)
follows the branch order of `case9`. Keep `docs/_build/` out of Git.

## Follow a solve through the source

Run [setup_baladin](../setup_baladin.m) from the project root to add the
solver, examples and tests to the MATLAB path for the current session.
[run_distopf](../src/solver/BALADIN/run_distopf.m) loads the case and
[solver settings](../src/solver/BALADIN/option/baladin_options.m).
The driver adds the model and auxiliary folders for the duration of the call.

1. [assign_bus_area](../src/app/@MatPowerCasefile/assign_bus_area.m) labels the buses. [split_mpc](../src/app/@splitMPC/split_mpc.m) orders core buses before copies in each region.
2. [create_distributed_opf](../src/app/@parseDistProblem/create_distributed_opf.m) builds the [regional subproblems](../src/app/@parseDistProblem/create_local_opf_rec.m) and [consensus matrices](../src/app/@parseDistProblem/create_local_consensus_matrix.m). The per-unit state `[U; W; Pg; Qg]` corresponds to $(u_\ell,w_\ell,p_\ell^g,q_\ell^g)$. Costs use MW.
3. [create_local_derivative_rec](../src/app/create_OPF/rectangular/create_local_derivative_rec.m) provides analytical derivatives. [initialALADIN](../src/solver/BALADIN/@initialALADIN/initialALADIN.m) sets a common cost scale. [build_barrier_functions](../src/solver/BALADIN/@decoupledNLP/build_barrier_functions.m) introduces positive slacks.
4. [run_distributed_algorithm](../src/solver/BALADIN/run_distributed_algorithm.m) solves the [regional NLPs](../src/solver/BALADIN/@decoupledNLP/solve_nlp_sqp.m) in sequence. [localDerivative](../src/solver/BALADIN/aux_func/localDerivative.m) condenses the coordination system and recovers regional steps.
5. [check_termination_condition](../src/solver/BALADIN/@coupledQP/check_termination_condition.m) evaluates the barrier and original KKT residuals.
6. [solution_back_to_mpc](../src/app/@parseDistProblem/solution_back_to_mpc.m) uses the core bus voltages. [calc_branch_flow](../src/app/@parseDistProblem/calc_branch_flow.m) evaluates each branch once. The driver restores the external order and reference angle and verifies feasibility.

See the [formulation](formulation.md), [BALADIN iteration](algorithm.md)
and [MATLAB walkthrough](walkthrough.md) for the two-region example.

## Partition results

[Convergence by region count](convergence.md) records the results for
the [packaged CSVs](../src/data/partitions). Use the
[benchmark examples](benchmarks.md) to repeat the checks in MATLAB.

## GitHub Pages

After a push or merge to `main`, the [MATLAB workflow](../.github/workflows/matlab.yml)
runs the regression tests, then builds and checks the guide. If both checks
pass, GitHub Pages publishes `docs/_build/html`. If either check fails, the
current site stays online. Leave the old `gh-pages` branch as it is.

Pull requests to `main` and manual runs check the changes without publishing.
To test a branch, open [Actions](https://github.com/xinliang-dai/BALADIN.m/actions/workflows/matlab.yml),
select **Run workflow** and choose the branch. A successful manual run
also saves the built site as the `github-pages` artifact.
