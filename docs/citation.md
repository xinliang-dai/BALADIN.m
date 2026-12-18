# Citation and licenses

## BALADIN.m

Our [paper](https://arxiv.org/abs/2503.24086) has been accepted for publication in
*IEEE Transactions on Power Systems*.

Xinliang Dai, Yuning Jiang, Yi Guo, Colin N. Jones, Moritz Diehl and Veit
Hagenmeyer. [Distributed AC Optimal Power Flow: A Scalable Solution for
Large-Scale Problems](https://arxiv.org/abs/2503.24086), 2025.
[doi:10.48550/arXiv.2503.24086](https://doi.org/10.48550/arXiv.2503.24086).

```bibtex
@misc{dai2025distributedacopf,
  author = {Dai, Xinliang and Jiang, Yuning and Guo, Yi and Jones, Colin N. and Diehl, Moritz and Hagenmeyer, Veit},
  title  = {Distributed {AC} Optimal Power Flow: A Scalable Solution for Large-Scale Problems},
  year   = {2025},
  doi    = {10.48550/arXiv.2503.24086},
  url    = {https://arxiv.org/abs/2503.24086}
}
```

## Software and networks

We used [MATPOWER 8.1 and MIPS](https://matpower.org/citing/) for the
centralized solutions and [KaFFPa from KaHIP](https://github.com/KaHIP/KaHIP)
for the [partition benchmark](convergence.md).

The original [MATPOWER cases](https://github.com/MATPOWER/matpower/tree/8.1/data)
give the data sources and terms for each network. In MATLAB, use
`help case1354pegase`, for example. The benchmark results use the following
network references.

| Networks | References |
| --- | --- |
| RTE and PEGASE | [Josz et al.](https://arxiv.org/abs/1603.01533), [Fliscounakis et al.](https://doi.org/10.1109/TPWRS.2013.2251015) |
| `case8387pegase` | [Villella et al.](https://doi.org/10.1109/ISGTEurope.2012.6465783), [Capitanescu and Wehenkel](https://doi.org/10.1016/j.epsr.2012.10.001) |
| ACTIVSg and SyntheticUSA | [Birchfield et al. (2017)](https://doi.org/10.1109/TPWRS.2016.2616385), [Birchfield et al. (2018)](https://doi.org/10.1109/TPWRS.2018.2813525) |
| `case60nordic` | [Capitanescu](https://doi.org/10.1049/iet-gtd.2019.1783) |
| `case1197` | [Masoum et al.](https://doi.org/10.1049/iet-gtd.2010.0574), [Grainger and Civanlar](https://doi.org/10.1109/TPAS.1985.318842) |

## Licenses

The [public project](https://github.com/xinliang-dai/BALADIN.m) uses the
<a href="_static/LICENSE.txt">MIT license</a> for this guide. The original
solver code carries a separate BSD 3-Clause notice. Case files, network
data and partition assignments fall outside these software licenses.

The website uses <a href="_static/Sphinx.txt">Sphinx</a> and the
<a href="_static/sphinx-rtd-theme.txt">Read the Docs theme</a>.
