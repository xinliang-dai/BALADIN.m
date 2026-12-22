# Lower a line limit in case9

What happens to generation cost if you lower the rating of the line
between buses 6 and 7 from 150 to 20 MVA? Change only this line
(**branch 5** in MATPOWER). Keep demand and the two regions fixed.

After [setup](install.md), run `example_case9_line_limit` to print the
comparison. If you have the original v1 download, use the
[MATLAB script](../src/example/example_case9_line_limit.m) or follow the
steps below in one session.

![Branch 5 connects bus 6 in region 1 to bus 7 in region 2. Branch 9 is the other line between the regions.](figures/case9-partition.svg)

## 1. Solve the original case

`define_constants` gives names to MATPOWER’s table columns.
Use the voltages in the case file as the starting point for both solves.

```matlab
define_constants;
opt = struct('start', 'case', 'print_level', 0);
[base, flag] = run_distopf('case9', 2, opt);
assert(flag, base.baladin.message)
```

The `2` selects the saved two-region split. If `assert` stops the example,
[check the failed run](troubleshooting.md#the-solver-returns-a-false-flag)
before comparing costs.

## 2. Change one rating and solve again

Load a fresh copy of the input data. Set `RATE_A` in row 5 of the branch
table to 20 MVA. The original file stays unchanged. This limits the power
flow. [Branch angle limits](troubleshooting.md#branch-angle-limits) are
a separate constraint that this release cannot enforce.

```matlab
mpc = loadcase('case9');
mpc.branch(5, RATE_A) = 20;
[limited, flag] = run_distopf(mpc, base.baladin.region, opt);
assert(flag, limited.baladin.message)
```

The second call passes the edited case, so it needs
[one region label per bus row](partitions.md#supply-a-vector). Only the
line rating changed. The bus rows are still in the same order, so we can
reuse `base.baladin.region`. Both calls use `start = 'case'`.
To check both solves afterward, type `[base.success, limited.success]`.
Both values should be `1`.

## 3. Check both ends of the line

The limit applies at each end. `hypot` combines active power (MW) and
reactive power (MVAr) into apparent power (MVA). On branch 5, `PF` and
`QF` are measured at bus 6, while `PT` and `QT` are measured at bus 7.
`PG` gives generator output in MW.

```matlab
before = hypot(base.branch(5, [PF PT]), base.branch(5, [QF QT]));
after = hypot(limited.branch(5, [PF PT]), limited.branch(5, [QF QT]));
bus2 = base.gen(:, GEN_BUS) == 2;

fprintf('Bus 6 (MVA)   %12.3f %12.3f\n', before(1), after(1))
fprintf('Bus 7 (MVA)   %12.3f %12.3f\n', before(2), after(2))
fprintf('Bus 2 (MW)    %12.3f %12.3f\n', base.gen(bus2, PG), limited.gen(bus2, PG))
fprintf('Cost          %12.5E %12.5E\n', base.f, limited.f)
```

The first column shows the original solution and the second shows the
solution with the lower rating.

| Quantity | Original (150 MVA) | Limited (20 MVA) |
| --- | ---: | ---: |
| Branch 5 at bus 6 (MVA) | 38.557 | 20.000 |
| Branch 5 at bus 7 (MVA) | 42.407 | 20.000 |
| Generator at bus 2 (MW) | 134.321 | 164.904 |
| Generation cost | 5.29669E+03 | 5.48685E+03 |

The original solution needs **42.407 MVA** at the bus 7 end, more than
twice the new limit. To meet the same demand, the generator at bus 2
supplies **30.583 MW more**, while the generators at buses 1 and 3
supply less. Together they cost **3.59% more**.

## Try a 50 MVA limit

Would the cost still rise? Both original flows fit below 50 MVA.
Run this separate block after the 20 MVA example.

```matlab
mpc.branch(5, RATE_A) = 50;
[looser, flag] = run_distopf(mpc, base.baladin.region, opt);
assert(flag, looser.baladin.message)
fprintf('Generation cost %.5E\n', looser.f)
```

The cost rounds to **5.29669E+03** again. To explore further, inspect the
[other generators and line flows](results.md#dispatch-voltages-and-flows)
or [step through the nine-bus model](walkthrough.md).
