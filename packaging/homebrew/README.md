# team on Homebrew

`team.rb` installs `team` and `herdr-wt` on a Mac with Homebrew, with no Nix. It runs the same `build.sh` as `default.nix`, with Homebrew's bash 5 and GNU tools first on `PATH`. `crew` isn't in it on purpose.

It assumes `agent-tools/` has moved to its own repo, with `build.sh` at the root.

## Setting it up (once)

1. **Split `agent-tools/` out of homenix**, with its history:
   ```bash
   git -C ~/Documents/work/homenix subtree split --prefix agent-tools -b agent-tools-split
   ```
   Then push that branch as `main` of a new private repo, `OWNER/agent-tools`. homenix then takes the tools as a flake input (`agent-tools.url = "github:OWNER/agent-tools"`) instead of `./agent-tools`, and the repo needs a `flake.nix` of its own exposing `default.nix`.
2. **Make the tap**: a private repo named `OWNER/homebrew-tools`, with this file as `Formula/team.rb`. Replace `OWNER` in `homepage` and `url`.
3. **Release**: tag `agent-tools` (`v0.1.0`), and put the tag and its commit in the formula's `tag:`, `revision:` and `version`.

## For a teammate

They need read access to both repos, and git signed in to GitHub (`gh auth login` sets that up).

```bash
brew tap OWNER/tools https://github.com/OWNER/homebrew-tools
```

```bash
brew install team
```

Updates: `brew upgrade team` after each new tag in the formula.

## Before tagging a change

```bash
brew install --build-from-source ./Formula/team.rb && brew test team && brew audit --strict team
```
