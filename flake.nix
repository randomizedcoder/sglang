{
  description = "Borrow checking SGLang C++ with borrIR";

  inputs = {
    borrir.url = "github:randomizedcoder/borrir";
    nixpkgs.follows = "borrir/nixpkgs";
  };

  outputs =
    {
      nixpkgs,
      borrir,
      ...
    }:
    let
      forSystems = nixpkgs.lib.genAttrs [
        "x86_64-linux"
        "aarch64-linux"
      ];
      analysis = forSystems (
        system:
        import ./nix {
          pkgs = nixpkgs.legacyPackages.${system};
          inherit (borrir.packages.${system}) borrir;
        }
      );
    in
    {
      packages = forSystems (system: analysis.${system}.packages);
      checks = forSystems (system: analysis.${system}.checks);
      devShells = forSystems (system: {
        default = analysis.${system}.shell;
      });
      formatter = forSystems (system: nixpkgs.legacyPackages.${system}.nixfmt);
    };
}
