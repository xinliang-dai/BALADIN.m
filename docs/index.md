# Distributed AC optimal power flow

BALADIN.m extends [MATPOWER](https://matpower.org/) to solve distributed
AC optimal power flow. This release solves the regions one at a time
and uses Barrier ALADIN to coordinate their boundary voltages.

## Solve the nine-bus case

With [MATPOWER installed](https://matpower.org/about/get-started/), open
the folder containing `README.md` and `src` in MATLAB.
Run [setup](install.md) once per session.

- If `setup_baladin.m` is next to `README.md`, run `setup_baladin`.
- If it is inside `src` (v1), run `addpath('src'); setup_baladin`.

The `2` selects the saved split of `case9` into two regions.
Two lines connect the regions, one between buses 6 and 7 and one between buses 9 and 4.

```matlab
opt = struct('print_level', 0);
[results, flag] = run_distopf('case9', 2, opt);
assert(flag, results.baladin.message)
fprintf('Generation cost %.5E\n', results.f)
```

Expect **Generation cost 5.29669E+03**. The example prints the cost only if
the solver converged and the network passed its checks. If the example
stops, read the message and see [troubleshooting](troubleshooting.md).

Next, [lower a line limit in case9](line-limit.md) and see how much
more power the generator at bus 2 supplies.

[Read the results](results.md) or [see the iteration log](options.md#read-the-iteration-log).
Run `test_distopf` to compare costs with MATPOWER’s MIPS solver.
See [costs](examples.md) and [computing times](examples.md#iterations-and-computing-times)
for six networks or browse the [benchmarks for all 29 networks](convergence.md).

[GitHub](https://github.com/xinliang-dai/BALADIN.m) · [Paper](https://doi.org/10.48550/arXiv.2503.24086)

```{toctree}
:caption: User guide
:maxdepth: 1

install
line-limit
examples
partitions
options
results
troubleshooting
```

```{toctree}
:caption: Benchmarks
:maxdepth: 1

convergence
benchmarks
testing
```

```{toctree}
:caption: Method and implementation
:maxdepth: 1

formulation
algorithm
walkthrough
citation
```

```{toctree}
:caption: Third-party support
:maxdepth: 1

third-party
```

```{toctree}
:caption: MATLAB reference
:maxdepth: 1

run_distopf
baladin_options
test_baladin
```
