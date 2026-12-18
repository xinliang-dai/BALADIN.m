# Choose a partition

Each in-service bus belongs to one region. A tie line connects two regions.

## Choose the number of regions

Use a MATPOWER case name and a count from the
[convergence table](convergence.md). For example, `case118` has
assignments for 2 and 5 regions. The five-region assignment has 21 tie lines.

```matlab
[results, flag] = run_distopf('case118', 5);
assert(flag, results.baladin.message)
[results.baladin.regions, results.baladin.tie_lines]
```

A count selects the case voltages unless you set `opt.start`.
The CSVs also contain unsuccessful runs. Check `flag` before using
the solution. If you request a missing count, MATLAB lists the available counts.

## Supply a vector

For modified data, supply one label per input bus row. Labels on the
in-service buses must run from 1 to the number of regions.

```matlab
region = [1 2 3 1 1 3 3 2 2]';
[results, flag] = run_distopf('case9', region);
assert(flag, results.baladin.message)
results.baladin.region
```

Passing `[]` uses the original `BUS_AREA` column. Omitting the second
input selects a named example when available, otherwise `BUS_AREA`.
These calls default to flat voltages.

## Read a saved assignment

The rows of `src/data/partitions/<case>.csv` give the region count,
the number of tie lines and one label per bus in input row order.
Read the labels before calling `ext2int`, which may remove buses.

```matlab
[region,ties] = MatPowerCasefile.read_partition('case118',118,5);
```

To generate another partition, see [third-party support](third-party.md).
