{
  description = "team, crew and reka: Claude Code agent teams in the Herdr app";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";

  # nix profile add github:irfancoder/agent-tools        # all of them
  # nix profile add github:irfancoder/agent-tools#team   # or one of them
  # homenix imports default.nix with its own nixpkgs instead (a non-flake input).
  outputs =
    { nixpkgs, ... }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" "x86_64-darwin" ];
      forSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in
    {
      packages = forSystems (pkgs: rec {
        agent-tools = pkgs.callPackage ./default.nix { };
        inherit (agent-tools) team crew reka herdr-wt;
        default = agent-tools;
      });
    };
}
