# BALADIN.m

**We are preparing BALADIN.m for its first public release.** The MATLAB source code, documentation, and numerical examples will be available here.

BALADIN.m is a [MATPOWER](https://matpower.org/) extension for solving distributed AC optimal power flow (AC OPF) problems with the Barrier ALADIN algorithm. It divides a power network into regions and coordinates their solutions so that neighboring regions agree on the voltages at shared buses.

The first release will solve the regional problems sequentially in a single MATLAB session. It will require only MATLAB and MATPOWER.

## Citation

If you use BALADIN.m in your research, please cite our paper.

Xinliang Dai, Yuning Jiang, Yi Guo, Colin N. Jones, Moritz Diehl, and Veit Hagenmeyer. “[Distributed AC Optimal Power Flow: A Scalable Solution for Large-Scale Problems](https://arxiv.org/abs/2503.24086).” *arXiv:2503.24086*, 2025. [doi:10.48550/arXiv.2503.24086](https://doi.org/10.48550/arXiv.2503.24086).

<details>
<summary>BibTeX</summary>

```bibtex
@misc{dai2025distributedacopf,
  author        = {Dai, Xinliang and Jiang, Yuning and Guo, Yi and Jones, Colin N. and Diehl, Moritz and Hagenmeyer, Veit},
  title         = {Distributed {AC} Optimal Power Flow: A Scalable Solution for Large-Scale Problems},
  year          = {2025},
  eprint        = {2503.24086},
  archivePrefix = {arXiv},
  primaryClass  = {math.OC},
  doi           = {10.48550/arXiv.2503.24086},
  url           = {https://arxiv.org/abs/2503.24086}
}
```

</details>
