{ pkgs }:
{
  file,
  directory,
  flags,
}:
let
  inherit (pkgs) lib llvmPackages;
  root = ../.;
  src = lib.fileset.toSource {
    inherit root;
    fileset = lib.fileset.unions [
      (root + "/${file}")
      (lib.fileset.fileFilter (f: f.hasExt "h" || f.hasExt "hpp") (root + "/${directory}"))
    ];
  };
in
pkgs.runCommand "${baseNameOf file}.ll"
  {
    nativeBuildInputs = [
      llvmPackages.clang
      llvmPackages.llvm
    ];
  }
  ''
    cd ${src}
    clang++ -std=c++20 ${lib.escapeShellArgs flags} \
      -O0 -Xclang -disable-O0-optnone -fno-discard-value-names \
      -gline-tables-only -fdebug-compilation-dir=. -S -emit-llvm \
      ${lib.escapeShellArg file} -o "$TMPDIR/raw.ll"
    opt -S '-passes=inferattrs,function(sroa,mem2reg),cgscc(function-attrs)' \
      < "$TMPDIR/raw.ll" > "$out"
  ''
