# What's new in v1.1

BALADIN.m v1.1 makes it easier to run your first case and check a solution.
We tested it with MATLAB R2025a and MATPOWER 8.1.

[Download v1.1 on GitHub](https://github.com/xinliang-dai/BALADIN.m/releases/tag/v1.1)
or [check your installation](install.md#check-the-installation).

## Set up once per session

Open the folder containing `setup_baladin.m` in MATLAB and run this once.

```matlab
setup_baladin
```

The setup file now sits in the project root. It adds the model and solver
folders to the MATLAB path so repeated solves can reuse them.

## See how a line limit changes cost

Run `example_case9_line_limit` to lower the limit between buses 6 and 7
from 150 to 20 MVA. In this example, the generator at bus 2 supplies
30.583 MW more and generation cost rises by **3.59%**.
The [step-by-step tutorial](line-limit.md) shows how to check both ends
of the line and explain the change in dispatch.

## Compare BALADIN with MIPS

`test_distopf` now shows [each solver's status](benchmarks.md#compare-with-mips).
It keeps measured violations when a run fails and reports a cost gap only
when both solutions pass the checks.

Run `test_distopf('all')` to compare [six networks](examples.md) from 9 to
70,000 buses. The guide now lists [iteration counts and computing times](examples.md#iterations-and-computing-times).
BALADIN still runs one region at a time. The parallel column estimates
the time with one worker per region and excludes communication overhead.
