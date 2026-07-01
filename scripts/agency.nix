{ lib, runCommand, makeWrapper, coreutils, findutils, trees }:

runCommand "agency"
{
  nativeBuildInputs = [ makeWrapper ];
  meta.description = "Deploy nix-agency skills into coding-harness config dirs";
} ''
  mkdir -p "$out/bin"
  cp ${./agency.sh} "$out/bin/agency"
  chmod +x "$out/bin/agency"
  wrapProgram "$out/bin/agency" \
    --set CLAUDE_TREE ${trees.claude} \
    --set CODEX_TREE ${trees.codex} \
    --set GROK_TREE ${trees.grok} \
    --prefix PATH : ${lib.makeBinPath [ coreutils findutils ]}
''
