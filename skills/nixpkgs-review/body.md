# nixpkgs review

Review a nixpkgs derivation (a new package, a version bump, or a PR) against
current nixpkgs conventions. Work through the checklist; cite `file:line` for
each finding and prefer concrete diffs over vague advice.

## The PR workflow (maintainer → reviewer → merge)

How a change actually flows, per "Humbly Maintaining a NixOS Package"
(https://minor.gripe/posts/2025-11-18-humbly_maintaining_a_nix_package/):

**Maintainer, before opening the PR:**

```bash
# 1. Sync your fork with upstream, branch off master
git switch -c pkgname-1.2.3
# 2. Let the package's own updateScript bump version + hashes
nix-shell maintainers/scripts/update.nix --argstr package pkgname
# 3. Build and smoke-test locally against your working tree
nix-build -A pkgname          # or: nix-shell -p pkgname -I nixpkgs=./
# 4. ONE squashed commit — extra commits annoy other maintainers
git commit -m "pkgname: 1.2.2 -> 1.2.3"   # link the changelog in the body
# 5. Push and open the PR against upstream master
```

**Reviewer:**

```bash
# Checks out the PR in a sandbox, builds it, lets you run it, and
# posts a "built successfully on my machine" comment when done.
nixpkgs-review pr --post-result <PR-NUMBER>
```

**Merge:** once approved, someone with a **commit bit** merges it to unstable;
backporting to a stable release may or may not follow.

**Humble etiquette:** keep it to a single commit, link the upstream release
notes in the PR description, and respect that reviewers are spending their build
minutes on you — make the diff trivial to verify.

## Run these first

```bash
# Build + review a PR against your local nixpkgs checkout
nixpkgs-review pr <PR-NUMBER>          # builds changed packages, drops you in a shell
nix-build -A <attr>                    # build a single attr locally

# Static analysis / anti-pattern linters
nix run nixpkgs#nixpkgs-hammer -- <attr>   # nixpkgs-specific anti-patterns
statix check .                             # lints (with lib, empty patterns, ...)
deadnix .                                  # dead code / unused bindings
nix fmt                                    # nixfmt (RFC 166 official formatter)
```

## Packaging correctness

- Use `pname` + `version`, never a bare `name`.
- Prefer the **`finalAttrs` pattern** over `rec` so `src`/`meta` can reference
  siblings safely:
  `stdenv.mkDerivation (finalAttrs: { version = "1.2.3"; src = fetchFromGitHub { rev = "v${finalAttrs.version}"; ... }; })`.
- `src`: prefer `fetchFromGitHub` (owner/repo/rev/hash) or the appropriate
  `fetch*`. Pin an immutable `rev` (tag or commit), not a branch.
- Hashes must be **SRI** (`hash = "sha256-…";`), not legacy hex `sha256`.
- Don't override phases (`buildPhase`, `installPhase`) unless the upstream build
  system genuinely needs it — reach for the right builder/hook first.
- No hardcoded store-unfriendly paths (`/usr/bin`, `/bin/sh`); patch or wrap.
  Wrap runtime PATH/lib deps with `makeWrapper`/`wrapProgram`.

## Dependencies (get the split right)

- `nativeBuildInputs` — build-time tools that run on the **build** host:
  `pkg-config`, `cmake`, `makeWrapper`, `installShellFiles`, code generators.
- `buildInputs` — libraries linked into the output (run on the **host**).
- Miscategorizing these is the single most common review finding.
- Don't leak build tools into runtime closure; check `nix path-info -rsSh`.

## meta (block a merge if wrong)

- `description`: capitalized, **no** trailing period, no "A"/"The" prefix, no
  redundant package name.
- `homepage`, `changelog` when available.
- `license`: correct SPDX id from `lib.licenses` (verify against the upstream
  LICENSE file, not the README).
- `maintainers`: `with lib.maintainers; [ … ]`; add yourself only if committing.
- `mainProgram` when the package installs a primary executable.
- `platforms` accurate; mark `broken`/`hydraPlatforms` honestly.

## Tests & updates

- Add `passthru.tests` and/or `versionCheckHook` (or `testVersion`) to confirm
  the binary actually runs and reports the right version.
- Provide `passthru.updateScript` (often `nix-update-script`) for maintainability.
- For libraries, wire into a dependent's test where practical.

## Style

- **No top-level `with lib;`** — use `inherit (lib) …` or qualified `lib.foo`.
- Formatted with `nixfmt`; alphabetize input lists and dependency lists.
- Minimal diffs; don't reformat unrelated lines.

## Commit / PR conventions

- New package: `pkgname: init at 1.2.3`
- Update: `pkgname: 1.2.2 -> 1.2.3` (include changelog link in the body)
- One logical change per commit; PR description notes what was built/tested and
  on which platforms.

## Red flags to always call out

- Branch/`master` `rev`, missing/updated-but-unpinned hash.
- `buildInputs` holding build tools (or vice versa).
- `description` with trailing period / leading article / wrong SPDX license.
- Overridden phases that reimplement a standard builder.
- No test, no `mainProgram`, no `updateScript` on a leaf package.
- `with lib;` / `with pkgs;` at file scope; IFD or `--impure` requirements.

## See also

- **nix-package-pattern** — how to structure `package.nix` as a pure,
  `callPackage`-injected function.
- **new-flake** — authoring the flake that exposes the package and its checks.
