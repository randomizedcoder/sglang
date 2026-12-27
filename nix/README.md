# Borrow checking SGLang C++

From the repository root, run the pinned [borrIR fork](https://github.com/randomizedcoder/borrir)
over selected C++ sources. No GPU or installed SGLang environment is needed.

```sh
nix build .#analysis-borrir -o result-borrir
cat result-borrir/summary.txt
cat result-borrir/unique.txt
```

`nix build` produces the same report under `result/`. For a smaller run without
PyTorch headers, use `nix build .#analysis-borrir-quick -o result-borrir-quick`.
`nix flake check` builds the default report on the current system.

## Coverage

| Target | Sources |
| --- | --- |
| Quick, both Linux architectures | N-gram corpus, result, suffix automaton and trie |
| Default, x86_64 Linux | Quick plus KV cache, NUMA, shared memory, workspace, weak tensor references, HiCache hashing and HF3FS helpers |
| Default, aarch64 Linux | Quick only |

[scope.nix](scope.nix) lists the translation units and header dependencies.
The selection excludes the TVM FFI wrapper, GPU code, other CPU kernels,
Python and Rust. To expand it, add a source to a group with matching flags
or create a group. Keep source basenames unique and stage any new files so
Nix can see them.

## Reading a report

- `coverage.tsv` lists each LLVM module and the functions, instructions and
  diagnostics counted by borrIR. Totals include code from headers.
- `unique.txt` lists distinct SGLang locations and ownership codes for moves
  (E0001), frees (E0002), stack escapes (E0005), leaks (E0007) and conflicting
  branch states (E0008). `count.txt` counts these pairs.
- `aliasing.txt` separates borrow and provenance diagnostics. These rules
  can flag valid C++.
- `report.tsv` gives the source location, code, message and primary IR location
  for each diagnostic mapped to SGLang. Leaks point to the allocation in C++.
- `raw/*.json` retains all diagnostics, including dependency code and unmapped
  instructions. `ir/*.ll` contains the corresponding LLVM IR.

Findings are review leads. The build fails on tool errors, parse errors or
empty modules. It succeeds when the checker completes with findings.

Inspect a module's original diagnostics or rerun the checker directly.
The CLI exits with status 1 when it reports errors.

```sh
jq '.diagnostics[] | select(.code == "E0007")' result-borrir/raw/shm.cpp.ll.json
nix run .#borrir -- check --escape-on-call --assume-external-reads result-borrir/ir/trie.cpp.ll
```

The shared memory example requires the x86_64 report. `nix develop` provides
the same checker, Clang, LLVM tools and jq. To test a local checkout of the fork,
use `nix build .#analysis-borrir --override-input borrir "path:$HOME/Downloads/borrir"`.

## How it works

[ir.nix](ir.nix) compiles each file separately at `-O0` with line tables.
LLVM promotes stack values to registers and infers function attributes before
checking. [report.sh](report.sh) treats potentially capturing calls as ownership
handoffs and assumes external declarations read pointer arguments. These
assumptions can hide real issues. The checker works one function at a time.
[locations.awk](locations.awk) follows Clang debug metadata to the innermost
SGLang location available, including inline callers.

The lock file pins the fork and its nixpkgs input together. Use
`nix flake update borrir` to update both, then rerun `nix flake check`.
