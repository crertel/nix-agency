# nix-agency

A Nix flake for storing skills/prompts/config once and quickly deploying them
to whatever coding harness you're using — Claude Code, Codex, Grok, etc.

Each skill is authored **once** (a shared body + a little metadata) and
**rendered per-harness** into that harness's native layout. A small `agency`
CLI symlinks or copies the rendered files into `$HOME`.

(This is obviously an LLM-assisted project.)


## Layout

```
skills/<name>/
  skill.toml        # description, targets, per-harness options
  body.md           # shared content
  <harness>.md      # optional: override body.md for one harness (e.g. codex.md)
lib/default.nix     # skill discovery + per-harness rendering (in Nix)
scripts/agency.sh   # the deploy CLI
flake.nix
```

## Usage

```bash
# See what would be rendered for each harness
nix run . -- list

# Preview a deploy without touching the filesystem
nix run . -- deploy --dry-run all

# Install everything into $HOME (symlinks by default)
nix run . -- deploy all

# Only Claude, and copy instead of link (writable, good for hacking)
nix run . -- deploy --copy claude

# What's currently installed?
nix run . -- status

# Dev shell with `agency` on PATH
nix develop
```

Override the install root (handy for testing) with `AGENCY_DEST=/tmp/foo`.

## Where files land

| Harness | Rendered to (under `$HOME`)                       |
|---------|---------------------------------------------------|
| Claude  | `.claude/skills/<n>/SKILL.md` (or `commands/`, `agents/` by `kind`) |
| Codex   | `.codex/prompts/<n>.md`                            |
| Grok    | `.grok/commands/<n>.md`                            |

> **Note:** the Codex and Grok destination paths are best-effort defaults.
> If your install expects different locations, edit the `renderCodex` /
> `renderGrok` functions in `lib/default.nix` — that's the single source of
> truth for path + format per harness.

## Adding a skill

1. `mkdir skills/my-skill`
2. Add `skill.toml` (set `description`; optionally `targets` and a `[claude]`
   `kind`) and `body.md`.
3. `nix run . -- deploy all`

## Flake outputs

- `packages.<system>.agency` (also `default`) — the deploy CLI
- `packages.<system>.skills-{claude,codex,grok}` — the rendered trees, as
  inspectable derivations (`nix build .#skills-claude` then browse `result/`)
- `apps.<system>.default` / `.deploy` — `agency`
- `devShells.<system>.default`
