{ pkgs }:
let
  kernels = "python/sglang/kernels";
  ngram = "${kernels}/jit/csrc/ngram_corpus";
  cpu = "${kernels}/aot/csrc/cpu";
  cache = "python/sglang/srt/mem_cache";

  # Each source only sees its own directory's headers and declared dependencies.
  group =
    directory: flags: names:
    map (name: {
      file = "${directory}/${name}.cpp";
      inherit directory flags;
    }) names;

  python = [
    "-isystem"
    "${pkgs.python3}/include/python${pkgs.python3.pythonVersion}"
    "-isystem"
    "${pkgs.python3Packages.pybind11}/include"
  ];
  torchInclude = "${pkgs.python3Packages.torch.dev}/include";
  torch = [
    "-isystem"
    torchInclude
    "-isystem"
    "${torchInclude}/torch/csrc/api/include"
  ];

  # Match the baseline x86 flags in aot/csrc/cpu/CMakeLists.txt.
  cpuFlags = torch ++ [
    "-march=x86-64-v4"
    "-mavx512bf16"
    "-mavx512vnni"
    "-mavx512vbmi"
    "-mamx-tile"
    "-mamx-bf16"
    "-mamx-int8"
    "-fopenmp"
    "-isystem"
    "${pkgs.llvmPackages.openmp.dev}/include"
    "-isystem"
    "${pkgs.numactl.dev}/include"
    "-I${cpu}"
  ];
in
{
  # ngram_corpus_ffi.cpp requires the TVM FFI development headers.
  quick = group ngram [ ] [ "ngram" "result" "suffix_automaton" "trie" ];
  memory =
    group "${cache}/cpp_utils" (
      python
      ++ [
        "-std=c++17"
        "-DNDEBUG"
        "-mavx2"
        "-DTORCH_EXTENSION_NAME=hicache_hash_cpp_v2"
        "-isystem"
        "${pkgs.openssl.dev}/include"
      ]
    ) [ "hash_binding" ]
    ++ group "${cache}/storage/hf3fs" (
      python
      ++ torch
      ++ [
        "-DTORCH_EXTENSION_NAME=hf3fs_utils"
      ]
    ) [ "hf3fs_utils" ]
    ++ group "${kernels}/aot/csrc/memory" torch [ "weak_ref_tensor" ]
    ++ group cpu cpuFlags [
      "kvcache"
      "numa_utils"
      "shm"
      "workspace"
    ];
}
