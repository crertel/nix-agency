{
  description = "nix-agency: deploy skills/configs across coding harnesses (Claude Code, Codex, Grok)";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin" ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f system);
      pkgsFor = system: nixpkgs.legacyPackages.${system};
      agencyLibFor = system:
        import ./lib { lib = nixpkgs.lib; pkgs = pkgsFor system; };
    in
    {
      packages = forAllSystems (system:
        let
          pkgs = pkgsFor system;
          al = agencyLibFor system;
          agency = pkgs.callPackage ./scripts/agency.nix { trees = al.trees; };
        in
        {
          default = agency;
          agency = agency;
          skills-claude = al.trees.claude;
          skills-codex = al.trees.codex;
          skills-grok = al.trees.grok;
        });

      apps = forAllSystems (system:
        let program = "${self.packages.${system}.agency}/bin/agency";
        in {
          default = { type = "app"; inherit program; };
          deploy = { type = "app"; inherit program; };
        });

      devShells = forAllSystems (system:
        let pkgs = pkgsFor system;
        in {
          default = pkgs.mkShell {
            packages = [ self.packages.${system}.agency pkgs.jq ];
            shellHook = ''
              echo "nix-agency dev shell. Try: agency list  |  agency deploy --dry-run all"
            '';
          };
        });
    };
}
