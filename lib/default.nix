{ lib, pkgs }:

let
  skillsRoot = ../skills;

  # --- discovery ---------------------------------------------------------

  read = name:
    let
      dir = skillsRoot + "/${name}";
      meta = builtins.fromTOML (builtins.readFile (dir + "/skill.toml"));
      # A harness may override the shared body with <harness>.md
      bodyFor = harness:
        let override = dir + "/${harness}.md";
        in if builtins.pathExists override
        then builtins.readFile override
        else builtins.readFile (dir + "/body.md");
    in
    {
      inherit name meta;
      body = bodyFor;
    };

  skills =
    let
      entries = builtins.readDir skillsRoot;
      dirs = lib.filterAttrs (_: t: t == "directory") entries;
    in
    lib.mapAttrsToList (name: _: read name) dirs;

  enabledFor = harness: skill:
    builtins.elem harness (skill.meta.targets or harnesses);

  # --- per-harness rendering --------------------------------------------
  # Each renderer returns { path; text; } where `path` is relative to $HOME.

  frontmatter = skill: ''
    ---
    name: ${skill.name}
    description: ${skill.meta.description}
    ---
  '';

  renderClaude = skill:
    let
      kind = skill.meta.claude.kind or "skill";
      body = skill.body "claude";
    in
    if kind == "skill" then {
      path = ".claude/skills/${skill.name}/SKILL.md";
      text = frontmatter skill + body;
    } else if kind == "command" then {
      path = ".claude/commands/${skill.name}.md";
      text = body;
    } else if kind == "agent" then {
      path = ".claude/agents/${skill.name}.md";
      text = frontmatter skill + body;
    } else throw "skill '${skill.name}': unknown claude.kind '${kind}'";

  # Codex reads reusable prompts from ~/.codex/prompts/<name>.md
  renderCodex = skill: {
    path = ".codex/prompts/${skill.name}.md";
    text = skill.body "codex";
  };

  # Grok (best-effort path; adjust here if your install differs)
  renderGrok = skill: {
    path = ".grok/commands/${skill.name}.md";
    text = skill.body "grok";
  };

  renderers = {
    claude = renderClaude;
    codex = renderCodex;
    grok = renderGrok;
  };

  harnesses = builtins.attrNames renderers;

  filesFor = harness:
    map renderers.${harness} (builtins.filter (enabledFor harness) skills);

  mkTree = harness:
    let files = filesFor harness;
    in pkgs.runCommand "agency-${harness}" { } (''
      mkdir -p "$out"
    '' + lib.concatMapStringsSep "\n"
      (f: ''
        mkdir -p "$out/$(dirname ${lib.escapeShellArg f.path})"
        cp ${pkgs.writeText "${harness}-${baseNameOf f.path}" f.text} "$out/${f.path}"
      '')
      files);

  trees = lib.genAttrs harnesses mkTree;

in
{
  inherit skills trees filesFor harnesses;
}
