# team, crew, reka and herdr-wt: Claude Code agent teams as herdr-core (hc)
# terminals, so every agent shows in the Herdr app. Built for NixOS (homenix
# imports this file) and macOS (this repo's flake: #agent-tools, or just #team).
# Homebrew builds team from the same build.sh (irfancoder/homebrew-tools). They
# only run from a terminal in the Herdr app.
#   team   a lead (it plans) plus builder and reviewer; you paste a ticket into
#          the lead (human in the loop). Roles in ./roles.
#   crew   a self-driving lead, builder pool and reviewer pool on an agent-kit
#          project: you agree a goal with the lead and it runs to DONE or
#          BLOCKED on its own, routed by crew tick (a script). Prompt slices in
#          ./crew/roles.
#   reka   one ux agent: you agree a UX plan, lock a concept on impeccable's
#          decision page, approve a standalone prototype, and get a .design/
#          handoff to build from. Its prompt in ./reka/roles; the format in
#          ./docs/design-format.md.
# From the machine, not this package: hc (installed by the Herdr app), claude,
# pnpm (crew new) and tailscale (crew serve). See README.md.
{
  lib,
  stdenvNoCC,
  runtimeShell,
  symlinkJoin,
  shellcheck,
  git,
  gh,
  jq,
  coreutils,
  gnused,
  gnugrep,
  gawk,
  lsof,
  nodejs_24,
}:

let
  # Each tool is built by build.sh, the same build Homebrew runs: its script
  # with lib.sh in front, its data (role prompts, crew's settings, from
  # crew/settings.sh) in share/agent-tools, and runtimeInputs first on PATH.
  # files: what the tool is built from, beyond build.sh and lib.sh, so a change
  # to one tool (or to the docs) doesn't rebuild the others.
  mkTool = name: files: runtimeInputs:
    stdenvNoCC.mkDerivation {
      pname = name;
      version = lib.fileContents ./VERSION;
      src = lib.fileset.toSource {
        root = ./.;
        fileset = lib.fileset.unions ([ ./build.sh ./lib.sh ./VERSION ] ++ files);
      };
      nativeBuildInputs = lib.optional (name == "crew") jq; # for crew/settings.sh
      dontConfigure = true;
      dontBuild = true;
      installPhase = ''
        runHook preInstall
        bash ./build.sh $out ${name} --bash ${runtimeShell} --path ${lib.makeBinPath runtimeInputs}
        runHook postInstall
      '';
      # What writeShellApplication checked before.
      doInstallCheck = true;
      nativeInstallCheckInputs = [ shellcheck ];
      installCheckPhase = ''
        runHook preInstallCheck
        ${runtimeShell} -n $out/bin/${name}
        shellcheck $out/bin/${name}
        runHook postInstallCheck
      '';
      meta.mainProgram = name;
    };

  herdr-wt = mkTool "herdr-wt" [ ./herdr-wt ] [ git coreutils gnused jq ];
  team = mkTool "team" [ ./team ./roles ] [ herdr-wt git jq coreutils gnused gnugrep ];
  crew = mkTool "crew" [ ./crew ] [ herdr-wt gh git jq coreutils gnused gnugrep gawk lsof nodejs_24 ];
  reka = mkTool "reka" [ ./reka ./docs/design-format.md ] [ herdr-wt gh git jq coreutils gnused gnugrep ];
in
# homenix installs them all; team, crew and reka are also packages of their
# own (the flake's packages.<system>.team, .crew and .reka), so a machine can
# have one.
symlinkJoin {
  name = "agent-tools";
  paths = [ herdr-wt team crew reka ];
  passthru = { inherit herdr-wt team crew reka; };
  meta.description = "team, crew and reka: Claude Code agent teams in the Herdr app";
}
