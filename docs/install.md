# Installation

MATLAB and MATPOWER are required. [Install MATPOWER](https://matpower.org/about/get-started/)
before running BALADIN.m. We tested MATLAB R2025a with MATPOWER 8.1.
The serial solver requires no additional MATLAB toolboxes.

From the project root, set up BALADIN.m once per MATLAB session and
run the nine-bus test.

```matlab
addpath('src')
setup_baladin
test_distopf
```

The [quick test](testing.md) compares BALADIN with MIPS. Run
`test_distopf('all')` for [six networks](examples.md).

The [included partitions](partitions.md) are ready to use.
To generate new partitions, see [KaHIP](third-party.md).
