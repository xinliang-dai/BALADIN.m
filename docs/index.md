# Distributed AC optimal power flow

BALADIN.m is a MATLAB extension to [MATPOWER](https://matpower.org/).
We solve the regional AC OPF problems in sequence and coordinate the
boundary voltages with Barrier ALADIN.

## Solve the nine-bus case

[Install MATPOWER](https://matpower.org/about/get-started/) before running
BALADIN.m. We tested MATLAB R2025a with MATPOWER 8.1.

```matlab
% Run once per MATLAB session from the BALADIN.m project root
setup_baladin

% Print every BALADIN iteration
opt = struct('print_level', 5);

% Solve case9 with the saved two-region partition
[results, flag] = run_distopf('case9', 2, opt);
```

The two regions share tie lines 6–7 and 9–4. BALADIN converges in 12
iterations. See the [iteration log](options.md#read-the-iteration-log)
for the output and a description of each column.

Use `test_distopf` to check this solution or `test_distopf('all')` to
[compare six cases](examples.md) with MIPS. See [convergence by region
count](convergence.md) for all 29 benchmark networks.

[GitHub](https://github.com/xinliang-dai/BALADIN.m) · [Paper](https://doi.org/10.48550/arXiv.2503.24086)

```{toctree}
:caption: User guide
:maxdepth: 1

install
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
