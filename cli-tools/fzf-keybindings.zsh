# fzf-keybindings.zsh — custom fzf-powered git functions
#
# This file provides three interactive git workflows built on fzf:
#   fco   — fuzzy checkout (branches, including remotes)
#   flog  — fuzzy git log browser with diff preview
#   fga   — fuzzy git add (multi-select staging)
#
# These complement fzf's built-in shell integration (Ctrl-T, Ctrl-R,
# Alt-C). They are NOT replacements — install fzf normally first, then
# source this file for the git-specific extras.
#
# ─────────────────────────────────────────────────────────────────────
# How to install
# ─────────────────────────────────────────────────────────────────────
#
# 1. Install fzf via your package manager:
#      macOS:  brew install fzf
#      Debian: apt install fzf
#      Then run the install script for keybindings:
#        $(brew --prefix)/opt/fzf/install     # macOS
#        /usr/share/doc/fzf/examples/install  # Debian
#
# 2. Copy this file to your dotfiles directory:
#      mkdir -p ~/.config/shell
#      cp fzf-keybindings.zsh ~/.config/shell/
#
# 3. Source it from your ~/.zshrc, AFTER the main fzf shell integration:
#      [[ -f ~/.config/shell/fzf-keybindings.zsh ]] && \
#        source ~/.config/shell/fzf-keybindings.zsh
#
# 4. Restart your shell. Test with: cd into any git repo, run `fco`.
#
# ─────────────────────────────────────────────────────────────────────
# Dependencies
# ─────────────────────────────────────────────────────────────────────
#
# - fzf (obviously)
# - git
# - A POSIX shell environment (zsh tested; bash should work)
# - For flog's preview: less with -R support (standard on macOS/Linux)
#
# Optional but nice:
# - delta (https://github.com/dandavison/delta) makes `git show` output
#   prettier in flog's preview window. Configured in your gitconfig
#   via [core] pager = delta — no changes needed here.

# ─────────────────────────────────────────────────────────────────────
# fco — fuzzy checkout
# ─────────────────────────────────────────────────────────────────────
#
# Lists all local and remote branches, lets you pick one with fzf, then
# checks it out. For remote branches, strips the `remotes/origin/` prefix
# so you check out a local tracking branch correctly.
#
# Example:
#   $ fco
#   [fzf opens with branch list]
#   > main
#     develop
#     feature/new-thing
#     remotes/origin/main
#     remotes/origin/develop
#   [select with arrow keys + Enter]
#
# Edge cases handled:
# - HEAD is filtered out (the `grep -v HEAD` clause)
# - Remote tracking branches: the sed strips `remotes/<remote>/` so git
#   creates a proper local branch instead of detached HEAD on the remote ref.

fco() {
  local branches branch
  branches=$(git branch -a | grep -v HEAD) &&
  branch=$(echo "$branches" | fzf +m) &&
  git checkout $(echo "$branch" | sed "s/.* //" | sed "s#remotes/[^/]*/##")
}

# ─────────────────────────────────────────────────────────────────────
# flog — fuzzy git log browser
# ─────────────────────────────────────────────────────────────────────
#
# Interactive git log with graph view, color, and a preview pane showing
# the full diff of the highlighted commit. Press Enter to view the
# commit in less; Ctrl-S to toggle sort order.
#
# Accepts the same arguments as `git log`, so:
#   $ flog                       # all commits
#   $ flog -- path/to/file       # commits touching that file
#   $ flog --author='Asif' -20   # last 20 commits by Asif
#
# Keybindings inside the fzf window:
#   Enter   — open the commit's full diff in less
#   Ctrl-S  — toggle sort order (chronological vs relevance)
#   Up/Down — navigate
#   Esc     — exit without selecting
#
# How the SHA extraction works (the grep -o magic):
#   git log emits commits as "<7-char-sha> <ref-decoration> <subject>".
#   grep -o '[a-f0-9]\{7\}' extracts the first 7-char hex string from
#   the line, which is reliably the short SHA. The | head -1 ensures
#   we get only that one, not e.g. a SHA mentioned later in the subject.

flog() {
  git log --graph --color=always --format="%C(auto)%h%d %s %C(black)%C(bold)%cr" "$@" |
  fzf --ansi --no-sort --reverse --tiebreak=index --bind=ctrl-s:toggle-sort \
      --preview 'echo {} | grep -o "[a-f0-9]\{7\}" | head -1 | xargs git show --color=always' \
      --bind "enter:execute:echo {} | grep -o '[a-f0-9]\{7\}' | head -1 | xargs git show | less -R"
}

# ─────────────────────────────────────────────────────────────────────
# fga — fuzzy git add
# ─────────────────────────────────────────────────────────────────────
#
# Lists modified and untracked files (respecting .gitignore), opens fzf
# in multi-select mode, and stages everything you pick. The preview pane
# shows the colored diff for the currently highlighted file.
#
# Workflow:
#   $ fga
#   [fzf opens with file list + diff preview on the right]
#   [Tab to multi-select, Enter to stage]
#
# Keybindings inside the fzf window:
#   Tab     — toggle selection (multi-select)
#   Enter   — stage all selected files
#   Up/Down — navigate, preview updates live
#   Esc     — exit without staging
#
# What this replaces:
#   git add -p  — patch mode, much more granular but slower
#   git add .   — stages everything, no preview, easy to commit junk
#   fga is the middle ground: per-file preview + selective add.
#
# Limitations:
# - Cannot stage individual hunks (use `git add -p` for that).
# - Does NOT include deleted files (git ls-files -m -o lists modified
#   and untracked, not deleted). For deletions: `git add -u` or `git rm`.

fga() {
  git ls-files -m -o --exclude-standard | fzf --multi --preview 'git diff --color=always {}' | xargs git add
}

# ─────────────────────────────────────────────────────────────────────
# End of fzf-keybindings.zsh
# ─────────────────────────────────────────────────────────────────────
