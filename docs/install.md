# Installation

You need MATLAB and [MATPOWER](https://matpower.org/about/get-started/).
We tested MATLAB R2025a with MATPOWER 8.1. The examples run without
additional MATLAB toolboxes. They include the [region assignments](partitions.md).
[KaHIP](third-party.md) is optional for creating new ones.

## Set up BALADIN.m

Download [BALADIN.m](https://github.com/xinliang-dai/BALADIN.m) and unzip it,
or use your existing copy. In MATLAB, set **Current Folder** to the folder
containing `README.md` and `src`. From there, run the command for your copy
once per MATLAB session.

| Location of the setup file | Command |
| --- | --- |
| `setup_baladin.m` next to `README.md` (current version) | `setup_baladin` |
| `src/setup_baladin.m` (v1 download) | `addpath('src'); setup_baladin` |

## Check the installation

You can now run BALADIN.m from any folder. Try the nine-bus example.

```matlab
test_distopf
```

The test compares BALADIN with MATPOWER’s MIPS solver. Look for
**2 regions** on the BALADIN row. Both costs round to **5.29669E+03**.
If the test finishes without an error, try [solving case9](index.md#solve-the-nine-bus-case)
or run the [full test suite](testing.md#regression-tests).

## If setup fails

Run `mpver` to check that MATLAB can find MATPOWER. If MATLAB cannot find
`mpver`, [install MATPOWER](https://matpower.org/about/get-started/) first.
If you have several copies of BALADIN.m, check which files MATLAB uses.

```matlab
which setup_baladin -all
which run_distopf -all
```

The first path for each command should point to the same copy of BALADIN.m.
If they differ, remove the unwanted copy from the MATLAB path and repeat setup
from the folder you want to use. See [troubleshooting](troubleshooting.md)
for other errors.
