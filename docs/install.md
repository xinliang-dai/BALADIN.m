# Installation

MATLAB and MATPOWER are required. [Install MATPOWER](https://matpower.org/about/get-started/)
before running BALADIN.m. We tested MATLAB R2025a with MATPOWER 8.1.
The serial solver requires no additional MATLAB toolboxes.

Set MATLAB's current folder to the project root, where `setup_baladin.m`
is located. Run `setup_baladin` once per MATLAB session. You can then
run the solver and tests from any folder.

```matlab
setup_baladin
test_distopf
```

The [quick test](testing.md) compares BALADIN with MIPS. Run
`test_distopf('all')` for [six networks](examples.md).

The [included partitions](partitions.md) are ready to use.
To generate new partitions, see [KaHIP](third-party.md).
