# team, crew and herdr-wt: Claude Code agent teams as herdr-core (hc)
# terminals, so every agent shows in the Herdr app. The same package builds for
# NixOS (homenix: modules/agent-team.nix) and macOS (`nix profile install
# .#agent-tools`). Both scripts only run from a terminal in the Herdr app.
#   team   a lead plus planner, builder and reviewer; you paste a ticket into
#          the lead (human in the loop). Roles in ./roles.
#   crew   a self-driving lead, planner, builder and reviewer on an agent-kit
#          project: you agree a goal with the lead and it runs to DONE or
#          BLOCKED on its own, woken by a heartbeat. Roles in ./crew/roles.
# From the machine, not this package: hc (installed by the Herdr app), claude,
# pnpm (crew new) and tailscale (crew serve). See README, "Agent team" and "Crew".
{
  lib,
  writeShellApplication,
  writeText,
  runCommand,
  linkFarm,
  symlinkJoin,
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
  # Each tool is its script with lib.sh (shared helpers and the look) in front.
  mkTool = name: file: args:
    writeShellApplication ({ inherit name; text = builtins.readFile ./lib.sh + builtins.readFile file; } // args);

  herdr-wt = mkTool "herdr-wt" ./herdr-wt { runtimeInputs = [ git coreutils gnused jq ]; };

  team = mkTool "team" ./team {
    runtimeInputs = [ herdr-wt git jq coreutils gnused gnugrep ];
    # Interpolated, so the roles are copied to the store and team depends on
    # them; a bare path ends up as an untracked string (garbage-collectable).
    runtimeEnv.AGENT_TEAM_ROLES = "${./roles}";
  };

  crewRoleNames = [ "lead" "planner" "builder" "reviewer" ];

  # Each crew role's system prompt: the shared preamble, then the role.
  crewRoles = runCommand "crew-roles" { } ''
    mkdir $out
    for r in ${lib.concatStringsSep " " crewRoleNames}; do
      { cat ${./crew/roles/preamble.md}; echo; cat ${./crew/roles}/$r.md; } > $out/$r.md
    done
  '';

  # The crew runs in dontAsk mode: anything not allowed here (or in the repo's
  # own .claude/settings.json) is refused, so nothing waits on an approval.
  # Managed settings (homenix's claude-code.nix) still apply on top. These
  # rules keep agents on the expected path and stop accidents; they aren't a
  # security boundary (node or pnpm can run anything). The boundary is the
  # repo-scoped token, plus branch protection where GitHub allows it (a
  # private repo needs a paid plan), which `crew start` sets up if it can.
  # The push rules in deny are a fast path: `crew hook` is the push guard.
  crewPermissions = {
    allow =
      [ "Read" "Edit" "Write" "Glob" "Grep" "WebSearch" "WebFetch" "Task" "Agent" "TodoWrite" ]
      # The skills the roles run: the reviewer's /code-review, and /impeccable
      # for design work and design reviews. The builder's /simplify is in
      # crewExtraAllow.
      ++ lib.concatMap (k: [ "Skill(${k})" "Skill(${k} *)" ]) [ "code-review" "impeccable" ]
      ++ map (c: "Bash(${c}:*)") (
        map (s: "git ${s}") [
          "status" "diff" "log" "show" "fetch" "switch" "checkout" "branch" "rev-parse" "add" "ls-tree" "worktree list"
          "commit" "push" "rebase" "restore" "stash" "merge-base" "ls-files" "rm" "mv" "clone"
        ]
        ++ map (s: "gh pr ${s}") [
          "list" "view" "create" "edit" "ready" "comment" "checkout" "diff" "close" "checks"
        ]
        # Reading issues (the goal and your decisions live there); only the
        # lead writes them (crewExtraAllow).
        ++ map (s: "gh issue ${s}") [ "view" "list" ]
        # Talking to crewmates, never starting or ending terminals.
        ++ map (s: "hc ${s}") [ "send" "ls" "get" "read" "wait" ]
        ++ [
          "crew check-features" "crew status" "crew pause" "crew env" "crew agent"
          # npm, yarn and bun for adopted repos that use them; they and python3 can run anything, as pnpm can.
          "pnpm" "npx" "npm" "yarn" "bun" "node" "python3" "./.agent/init.sh" ".agent/init.sh"
          "cd" "ls" "cat" "head" "tail" "wc" "grep" "rg" "find" "jq" "mkdir" "cp" "mv" "echo"
          "date" "test" "sort" "diff" "chmod +x" "pwd" "touch"
        ]
        ++ lib.concatMap (flag: map (host: "curl ${flag}http://${host}") [ "localhost" "127.0.0.1" ]) [ "" "-s " ]
      );
    deny = [
      # Not --force-with-lease, which crew hook allows on a feat/ branch.
      "Bash(git push --force)" "Bash(git push --force *)" "Bash(git push -f:*)" "Bash(git push origin main:*)"
      "Bash(git push origin HEAD:main:*)" "Bash(*--no-verify*)"
      "Bash(gh api:*)" "Bash(gh repo:*)" "Bash(gh secret:*)" "Bash(gh auth:*)" "Bash(sudo:*)"
      "Bash(hc run:*)" "Bash(hc kill:*)" "Bash(hc rm:*)" "Bash(hc server:*)"
      "Read(~/.config/crew/**)" "Read(./.env)" "Read(./.env.*)"
    ];
  };
  crewExtraAllow = {
    # The lead manages the issues: the owner's channel, as its reports are.
    lead = map (s: "Bash(gh issue ${s}:*)") [ "create" "edit" "comment" "close" "reopen" ];
    builder = [ "Skill(simplify)" "Skill(simplify *)" ];
    reviewer = [ "Bash(gh pr merge:*)" ];
  };
  crewSettings = linkFarm "crew-settings" (
    map (r: {
      name = "${r}.json";
      path = writeText "crew-${r}.json" (builtins.toJSON {
        permissions = crewPermissions // {
          allow = crewPermissions.allow ++ (crewExtraAllow.${r} or [ ]);
        };
        # Playwright's ldd check before a launch can't see nix-ld's libraries
        # on NixOS, so it fails although the browser runs (homenix also sets
        # this system-wide, but crew terminals don't read the login env).
        env.PLAYWRIGHT_SKIP_VALIDATE_HOST_REQUIREMENTS = "1";
        # Before every tool call: refuses it while `crew pause` is on, checks
        # feature_list.json before a `git commit`, and refuses a push to main or a
        # force push (see `crew hook`).
        hooks.PreToolUse = [
          { matcher = "*"; hooks = [ { type = "command"; command = "crew hook"; } ]; }
        ];
      });
    }) crewRoleNames
  );

  crew = mkTool "crew" ./crew/crew {
    runtimeInputs = [ herdr-wt gh git jq coreutils gnused gnugrep gawk lsof nodejs_24 ];
    runtimeEnv = {
      CREW_ROLES = crewRoles;
      CREW_SETTINGS = crewSettings;
    };
  };
in
symlinkJoin {
  name = "agent-tools";
  paths = [ herdr-wt team crew ];
  passthru = { inherit herdr-wt team crew; };
  meta.description = "team and crew: Claude Code agent teams in the Herdr app";
}
