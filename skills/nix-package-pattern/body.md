# Nix packaging pattern: package.nix / default.nix / flake.nix

A three-file layout that lets one package definition build from either your
channel or a pinned flake input, with no duplication. It's nixpkgs' own
structure in miniature.

## Architecture

- **`package.nix`** — the real package, a pure function of its inputs (imports
  nothing). It *declares* what it needs; the caller injects deps via
  `callPackage`.
- **`default.nix`** — thin entry point. `callPackage`s `package.nix` with deps
  from `<nixpkgs>` (the channel). Kept overridable so `<nixpkgs>` is a default,
  not baked in.
- **`flake.nix`** — thin entry point. `callPackage`s the **same** `package.nix`,
  but with deps from the locked `nixpkgs` input.

## Key property

`package.nix` receives identical inputs no matter who calls it; only the
*injector* differs (channel vs lock). That invariance is the whole point.

## Why two entry points (the glibc point)

`<nixpkgs>` resolves to the channel already instantiated in the store, so
`stdenv`/`glibc`/etc. already have realized derivation hashes — nothing to fetch.
A flake pinning a different `nixpkgs` rev gives those same components different
hashes, so Nix pulls that closure (usually a download from `cache.nixos.org`,
but a full from-source rebuild if the rev is uncached).

So: **`default.nix` = cheap, impure, channel-following; flake = pinned,
reproducible.**

## Caveat

The two paths can drift, because `default.nix` follows whatever the channel is.
Non-issue if you lean on one path; occasional "why did that rebuild when I
switched?" surprise otherwise.

## Stubs

`package.nix`:

```nix
{ writeShellScriptBin }:
writeShellScriptBin "hello-stub" ''
  echo "Hello from the stub architecture"
''
```

`default.nix`:

```nix
{ pkgs ? import <nixpkgs> {} }:
pkgs.callPackage ./package.nix {}
```

`flake.nix`:

```nix
{
  description = "Stub for the package.nix / default.nix / flake.nix pattern";
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  outputs = { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin" ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f system);
    in {
      packages = forAllSystems (system: {
        default = nixpkgs.legacyPackages.${system}.callPackage ./package.nix {};
      });
    };
}
```

## Build

```bash
nix-build   # default.nix → deps from your channel, fetches nothing
nix build   # flake.nix   → deps from the pinned rev in flake.lock
```

## Scaling up

Swap `writeShellScriptBin` for `{ stdenv, lib }:` + `mkDerivation` for a real
build. The two entry points don't change at all — that invariance is the whole
point of the layout.

## See also

- **new-flake** — the fuller flake skeleton (checks, formatter, devShells,
  direnv) once the package grows beyond a single output.
- **nixpkgs-review** — packaging conventions to follow inside `package.nix`
  (finalAttrs, meta, dependency split) when contributing upstream.
