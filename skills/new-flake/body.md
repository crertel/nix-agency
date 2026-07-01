# Authoring a new Nix flake

Best practices for writing a `flake.nix` from scratch. Default to the plain
multi-system skeleton below; reach for `flake-parts` once the flake grows many
outputs/systems.

## Minimal multi-system skeleton (no extra inputs)

```nix
{
  description = "…";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin" ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (s: f nixpkgs.legacyPackages.${s});
    in {
      packages = forAllSystems (pkgs: { default = pkgs.hello; });
      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell { packages = [ pkgs.git ]; };
      });
      formatter = forAllSystems (pkgs: pkgs.nixfmt-rfc-style);
      checks = forAllSystems (pkgs: { build = self.packages.${pkgs.system}.default; });
    };
}
```

## Inputs hygiene

- Pin `nixpkgs` to a channel/rev; **commit `flake.lock`**.
- Dedupe transitive nixpkgs so you don't ship several copies:
  `inputs.foo.inputs.nixpkgs.follows = "nixpkgs";`
- Only add inputs you actually use. `flake-utils` is fine but the `genAttrs`
  helper above avoids the dependency entirely.
- Reference your own outputs/files via `self` (e.g. `self.packages.${system}`).

## Standard outputs (use the conventional names)

`packages.<system>.default`, `apps.<system>.default` (`{ type = "app"; program = "…"; }`),
`devShells.<system>.default`, `checks.<system>.*`, `formatter.<system>`,
`overlays.default`, `nixosModules.default`, `homeManagerModules.default`,
`lib`, `templates`. Sticking to these names makes `nix run`, `nix fmt`,
`nix flake check`, and downstream `follows` "just work".

## Per-system handling

- Small/medium: the `forAllSystems`/`genAttrs` helper above.
- Large (many outputs, modules, per-system + cross-cutting): **`flake-parts`** —
  it removes the manual per-system plumbing and scales cleanly.
- Get `pkgs` via `nixpkgs.legacyPackages.${system}`, or
  `import nixpkgs { inherit system; overlays = [ … ]; }` when you need overlays
  or config.

## Dev experience

- `formatter.<system>` = `nixfmt-rfc-style` so `nix fmt` works; run it in CI.
- Put buildable artifacts in `checks` so `nix flake check` is a real gate.
- `.envrc` with `use flake` (+ `nix-direnv`) for automatic shell loading.
- Optional but nice: `git-hooks.nix` for pre-commit (nixfmt/statix/deadnix),
  and a `templates.default` so `nix flake init -t .#default` scaffolds consumers.

## Reproducibility rules

- No impurity: avoid `builtins.currentSystem`, `currentTime`, `getEnv`, and
  anything needing `--impure`.
- Avoid IFD (import-from-derivation) unless you accept the eval cost.
- Never depend on files outside the flake's git tree — untracked files are
  invisible to `nix build` (`git add` before building).

## Verify

```bash
nix flake check          # eval all outputs + run checks
nix flake show           # inspect the output tree
nix fmt                  # format
nix build .#default && nix run .#default
```

## Anti-patterns to avoid

- Uncommitted `flake.lock`, or no lock at all.
- Duplicated nixpkgs because inputs don't `follows`.
- Non-standard output names that break `nix run`/`nix fmt` conventions.
- `with pkgs;` / `with lib;` at file scope; giant `let` blobs over `flake-parts`.
- Per-system logic that forgets darwin, or hardcodes a single system.

## See also

- **nix-package-pattern** — structure a *package* (package.nix/default.nix/
  flake.nix) so it builds from either your channel or the pinned input.
- **nixpkgs-review** — conventions and PR workflow when contributing to nixpkgs.
