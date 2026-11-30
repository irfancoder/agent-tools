# team (and herdr-wt, which it runs) for Homebrew. This file goes in the tap
# repo, as Formula/team.rb; see README.md here. crew isn't packaged for
# Homebrew on purpose: it's for homenix, not for work Macs.
class Team < Formula
  desc "Four Claude Code agents in the Herdr app: you lead, they build"
  homepage "https://github.com/OWNER/agent-tools"
  # By git tag, so a private repo installs with the user's own git login
  # (a release tarball URL would need a token Homebrew doesn't send).
  url "https://github.com/OWNER/agent-tools.git",
      tag:      "v0.1.0",
      revision: "0000000000000000000000000000000000000000"
  version "0.1.0"

  depends_on "bash" # the scripts need bash 4+; macOS has 3.2
  depends_on "coreutils"
  depends_on "gh" # team opens PRs with your `gh auth login`
  depends_on "gnu-sed"
  depends_on "grep"
  depends_on "jq"
  depends_on :macos

  def install
    bash = Formula["bash"].opt_bin/"bash"
    # GNU tools first on the scripts' PATH, as on NixOS. Opt paths, so they
    # survive upgrades of those formulae.
    path = %w[coreutils gnu-sed grep].map { |f| Formula[f].opt_libexec/"gnubin" }
    path << Formula["jq"].opt_bin
    system bash, "build.sh", prefix, "herdr-wt", "team",
           "--bash", bash,
           "--path", path.join(":"),
           "--share", opt_share/"agent-tools"
  end

  def caveats
    <<~EOS
      team runs only from a terminal in the Herdr app, and needs on this Mac:
        - the Herdr app, with this Mac added (it installs hc)
        - Claude Code (claude), signed in
        - gh, signed in: gh auth login
      Then, in a repo: team start
    EOS
  end

  test do
    assert_match "you lead, they build", shell_output("#{bin}/team help")
    assert_match ".herdr/worktrees", shell_output("#{bin}/herdr-wt dir")
  end
end
