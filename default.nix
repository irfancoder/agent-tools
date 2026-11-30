# team, crew and herdr-wt: Claude Code agent teams as herdr-core (hc)
# terminals, so every agent shows in the Herdr app. The same package builds for
# NixOS (homenix: modules/agent-team.nix) and macOS (`nix profile install
# .#agent-tools`, or just .#team), and Homebrew builds team from the same
# build.sh (packaging/homebrew). Both only run from a terminal in the Herdr app.
#   team   a lead plus planner, builder and reviewer; you paste a ticket into
#          the lead (human in the loop). Roles in ./roles.
#   crew   a self-driving lead, planner, builder and reviewer on an agent-kit
#          project: you agree a goal with the lead and it runs to DONE or
#          BLOCKED on its own, woken by a heartbeat. Roles in ./crew/roles.
# From the machine, not this package: hc (installed by the Herdr app), claude,
# pnpm (crew new) and tailscale (crew serve). See README, "Agent team" and "Crew".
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
  # to one tool (or to packaging/) doesn't rebuild the others.
  mkTool = name: files: runtimeInputs:
    stdenvNoCC.mkDerivation {
      pname = name;
      version = "0";
      src = lib.fileset.toSource {
        root = ./.;
        fileset = lib.fileset.unions ([ ./build.sh ./lib.sh ] ++ files);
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
in
# homenix installs all three; team and crew are also packages of their own
# (the flake's packages.<system>.team and .crew), so a machine can have one.
symlinkJoin {
  name = "agent-tools";
  paths = [ herdr-wt team crew ];
  passthru = { inherit herdr-wt team crew; };
  meta.description = "team and crew: Claude Code agent teams in the Herdr app";
}
