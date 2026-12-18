# Third-party notices

## MATPOWER and MIPS

BALADIN.m uses a separate [MATPOWER 8.1](https://github.com/MATPOWER/matpower/blob/8.1/LICENSE)
installation. The bound handling in [build_barrier_functions.m](src/solver/BALADIN/@decoupledNLP/build_barrier_functions.m)
adapts [MIPS 1.5.2](https://github.com/MATPOWER/mips/blob/1.5.2/LICENSE).
The following notice applies to those portions.

The upstream contributor lists are in [MATPOWER AUTHORS](https://github.com/MATPOWER/matpower/blob/8.1/AUTHORS) and [MIPS AUTHORS](https://github.com/MATPOWER/mips/blob/1.5.2/AUTHORS). MATPOWER’s BSD license excludes its case files.

```text
Copyright (c) 1996-2025, Power Systems Engineering Research Center (PSERC)
and individual contributors (see AUTHORS file for details).
All rights reserved.

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are
met:

1. Redistributions of source code must retain the above copyright
notice, this list of conditions and the following disclaimer.

2. Redistributions in binary form must reproduce the above copyright
notice, this list of conditions and the following disclaimer in the
documentation and/or other materials provided with the distribution.

3. Neither the name of the copyright holder nor the names of its
contributors may be used to endorse or promote products derived from
this software without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS
IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED
TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A
PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT
HOLDER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,
SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED
TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR
PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF
LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING
NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
```

## Test cases and partitions

The networks are loaded from MATPOWER. The release includes per-bus region
labels and benchmark results. We used [KaFFPa](https://github.com/KaHIP/KaHIP)
to generate the graph partitions. The package does not bundle KaHIP, MATPOWER
or network case files. See the [network references](docs/citation.md).
