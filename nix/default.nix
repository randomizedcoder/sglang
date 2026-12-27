{ pkgs, borrir }:
let
  inherit (pkgs) lib llvmPackages;
  scope = import ./scope.nix { inherit pkgs; };
  compile = import ./ir.nix { inherit pkgs; };

  runner = pkgs.writeShellApplication {
    name = "sglang-borrir-report";
    runtimeInputs = [
      borrir
      pkgs.coreutils
      pkgs.gawk
      pkgs.jq
    ];
    runtimeEnv.SOURCE_MAP = ./locations.awk;
    text = builtins.readFile ./report.sh;
  };

  report =
    name: units:
    let
      ir = pkgs.linkFarmFromDrvs "${name}-ir" (map compile units);
    in
    pkgs.runCommand name { } ''
      ${lib.getExe runner} ${ir} "$out"
    '';

  quick = report "sglang-borrir-quick" scope.quick;
  analysis =
    if pkgs.stdenv.hostPlatform.isx86_64 then
      report "sglang-borrir" (scope.quick ++ scope.memory)
    else
      quick;
in
{
  packages = {
    inherit borrir;
    default = analysis;
    analysis-borrir = analysis;
    analysis-borrir-quick = quick;
  };

  checks.analysis-borrir = analysis;

  shell = pkgs.mkShellNoCC {
    packages = [
      borrir
      llvmPackages.clang
      llvmPackages.llvm
      pkgs.jq
    ];
  };
}
