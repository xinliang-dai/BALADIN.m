# Check against centralized AC OPF

From the project root, run the nine-bus test.

```matlab
setup_baladin
test_distopf
```

For `case9` with two regions and two tie lines, the generation cost is
approximately **5.29669E+03**. To compare each saved partition for one
network, pass its MATPOWER case name.

```matlab
test_distopf('case118')
```

Run `test_distopf('all')` for the [six examples](examples.md) using the
case voltages. It prints costs and violations first, followed by
[iteration counts and times](examples.md#iterations-and-computing-times).
Use [the benchmarks](benchmarks.md) to select region counts or save the
numerical results.

## Regression tests

```matlab
report = test_baladin();
```

The [test suite](test_baladin.rst) checks the regional derivatives,
coordination step, bus numbering, partition loading and solution
reconstruction. It compares BALADIN with MIPS for `case9`, `case14`,
`case30`, `case57`, `case118`, `case300` and `case1354pegase`. The tests
use both flat and case voltages. The report shows the flat starts, so
iteration counts can differ from the six examples.

The three time columns use seconds with four decimal places. In this
report, `et` is the serial time, `et_parallel_est` is the parallel
estimate and `et_matpower` is the time reported by `runopf`.

Use `report = test_baladin(0);` to save the same numbers without printing.
The table retains full precision. In the report, `df` measures the absolute cost difference relative to the
MIPS cost. If the MIPS cost is zero, `df` gives the absolute difference.
`viol` gives the largest [network violation](results.md#feasibility) in
per unit.

See the [convergence table](convergence.md) for the results by case and
number of regions.
