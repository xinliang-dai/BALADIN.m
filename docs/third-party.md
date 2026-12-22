# KaHIP

Use [KaHIP](https://github.com/KaHIP/KaHIP) to generate new network
partitions. The [included partitions](partitions.md) require only
MATLAB and MATPOWER.

## Build KaFFPa

On macOS or Linux, run this command from the project root in a terminal
with Git, CMake and a C++ compiler on the `PATH`.

```sh
sh src/app/@KaHIP/build_kaffpa.sh
```

The script builds serial KaFFPa from KaHIP v3.33 in `src/app/@KaHIP`.
You can skip the build if MATLAB can find `kaffpa` on the system `PATH`.
The `KAFFPA` environment variable can point to a specific executable.

## Generate a partition

```matlab
% Run from the BALADIN.m project root
setup_baladin
test_kahip
[region, ties, row] = KaHIP.partition('case118', 5);
[results, flag] = run_distopf('case118', region, struct('start','case'));
fprintf('Passed %d | Tie lines %d | Violation %.2E p.u.\n', flag, ties, results.baladin.viol)
```

`region` gives one label per input bus row. `ties` counts the in-service
circuits between regions. `row` has the same format as a partition CSV
row. The call leaves the CSVs unchanged.

KaFFPa uses the strong configuration with 3% imbalance. The optional third
argument sets the random seed, which defaults to `0`. Different seeds can
give different partitions for the same number of regions.
