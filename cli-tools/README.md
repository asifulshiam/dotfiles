# cli-tools — modern CLI replacements that pay for themselves

This section covers the daily-driver CLI tools that replace or augment
their POSIX ancestors. Some have config files in subdirectories; most
just need installation and a shell alias. The goal isn't "use every
shiny new tool" — it's documenting which replacements survive long-term
because they're genuinely better, not just newer.

## The argument for replacing old tools

> "But `ls`, `cat`, `find`, and `grep` have worked for 40 years."

Yes. They've also accumulated 40 years of inconsistent flag conventions,
silent edge-case behaviors, and unhelpful defaults. The tools below
aren't replacements for the sake of novelty — each fixes a specific
recurring frustration:

- **eza** fixes `ls -lah` showing git status only via plugins (it's built in)
- **bat** fixes `cat`'s lack of syntax highlighting on a file you opened by accident
- **fd** fixes `find`'s POSIX flag soup (`-type f -name '*.py' -exec ...`)
- **ripgrep** fixes `grep -r`'s slowness on large repos and its lack of `.gitignore` awareness
- **fzf** fixes `Ctrl-R` history search being substring-only
- **zoxide** fixes `cd ../../../some/long/path` ergonomics
- **delta** fixes `git diff` being unreadable on dense changes

The cost is muscle memory: you'll alias-shadow some of these and then
break a script that called the original. See the **Aliasing footgun**
section below for the discipline that avoids that.

---

## Tested on

(See main repo README for the canonical Tested-on matrix. This section
ships configs that work everywhere those platforms are listed.)

---

## Tool inventory

| Tool | Replaces | Config file in this repo? | Install |
|------|----------|---------------------------|---------|
| **eza** | `ls` | No (aliases only) | `brew install eza` / `apt install eza` |
| **bat** | `cat` | `bat/config` | `brew install bat` / `apt install bat` |
| **fd** | `find` | No (aliases only) | `brew install fd` / `apt install fd-find` |
| **ripgrep** | `grep -r` | `ripgrep/config` | `brew install ripgrep` / `apt install ripgrep` |
| **fzf** | (new capability) | `fzf-keybindings.zsh` | `brew install fzf` / `apt install fzf` |
| **zoxide** | `cd` | No (init line in zshrc) | `brew install zoxide` / `apt install zoxide` |
| **delta** | `git diff` pager | No (config in gitconfig) | `brew install git-delta` / `apt install git-delta` |
| **htop** | `top` | No | `brew install htop` / `apt install htop` |
| **procs** | `ps` | No | `brew install procs` / `cargo install procs` |
| **VS Code extensions** | (editor tooling) | `vscode-extensions.txt` | `code --install-extension <id>` |

---

## eza — `ls` with git, colors, and tree mode built-in

`eza` is the actively-maintained fork of `exa` (which is now archived
and shouldn't be used in new setups — see the note at the end).

![eza --tree rendering this repository's own directory structure, with color-coded directories and highlighted README files](../assets/cli-tools/eza-tree.png)

**Why it's better than `ls`:**

- Git status column built in — no plugin needed
- Tree view without a separate `tree` binary (`eza --tree`)
- File icons that actually work in modern terminals (`--icons`)
- Sensible default colors that respect `LS_COLORS` if you've configured one

**Recommended aliases** (these live in `shell/zshrc` in this repo):

```zsh
alias ls='eza --icons --group-directories-first'
alias ll='eza -lah --icons --group-directories-first --git'
alias la='eza -lAh --icons --group-directories-first --git'
alias tree='eza --tree --icons --git-ignore'
```

**The exa-vs-eza thing:** the original `exa` project went unmaintained
in 2022. `eza` is a community fork that took over. Some old tutorials
still say `brew install exa` — that formula now actually points to
`eza` on macOS, but on Linux you may install the wrong (old) one.
Always reach for `eza` explicitly.

---

## bat — `cat` with syntax highlighting and a pager

The most universally-loved entry in this list. Drop-in `cat` replacement
that recognizes ~200 languages, integrates with `less` for paging, and
shows git modification markers.

![bat displaying check_system.sh with syntax highlighting, line numbers, a filename header, and the grid gutter](../assets/cli-tools/bat-vs-cat.png)

**Why it's better than `cat`:**

- Syntax highlighting on by default
- Line numbers
- Git markers in the gutter (`+`/`-`/`~` for added/removed/modified)
- Pages automatically for long files, acts as `cat` for short ones (via
  the `--pager='less -FR'` config in this repo's `bat/config`)

**Config file shipped:** [`bat/config`](bat/config) — sets pager and theme.

**The aliasing question:** This repo deliberately does NOT alias
`cat → bat`. Reason: `bat` has different flags than `cat` (e.g., `bat`
has no `-n` equivalent that means the same thing). Aliasing creates
script-breakage hazards. Use `bat` directly when you want highlighting,
`cat` when you want the raw bytes.

**Common usage:**

```bash
bat file.py                 # view with highlighting
bat -p file.py              # plain mode (no header, no line numbers)
bat --diff file.py          # show only modified lines (git-aware)
bat file1.json file2.json   # multiple files, with separators
git show HEAD -- file.py | bat -l py   # force language for piped input
```

---

## fd — `find`, but humane

`find`'s POSIX syntax (`find . -type f -name '*.py' -exec grep ...`) is
a relic. `fd` accepts a regex/glob as the first positional argument,
uses sensible defaults (skip `.git/`, respect `.gitignore`, ignore
hidden files unless asked), and parallelizes by default.

**Why it's better than `find`:**

- Intuitive syntax: `fd 'pattern'` works
- Respects `.gitignore` by default (huge speedup in code repos)
- Colorized output
- Parallel by default (`find` is single-threaded)
- Flag names humans can guess: `--type file`, not `-type f`

**Recommended aliases:** None! Don't alias `find → fd`. Same reason as
`cat → bat`: different flag syntax. POSIX `find -type f` is `fd --type
file` in fd. Scripts that call `find` will break. Just use `fd` directly
when you want the modern UX.

**Common usage:**

```bash
fd                          # list everything (respecting .gitignore)
fd '\.py$'                  # find Python files
fd --type file --extension md      # all markdown files
fd --hidden --no-ignore --exclude .git    # find everything including dotfiles
fd 'test' --exec wc -l {}   # parallel exec, like find's -exec
```

---

## ripgrep — `grep -r`, but 10× faster and gitignore-aware

`ripgrep` (`rg`) is what `grep -r` should have been. Recursively
searches a directory for a pattern, respecting `.gitignore`, skipping
binary files, and parallelizing across cores. Default behavior is so
sensible that most users never need to touch its flags.

**Why it's better than `grep -r`:**

- 10–100× faster on large codebases (parallel + Rust regex engine)
- Respects `.gitignore` by default — searches code, not `node_modules`
- Skips binary files automatically
- Smart case: lowercase pattern → case-insensitive, mixed case →
  case-sensitive (this repo's config enables this)
- Colorized output, line numbers, context flags

**Config file shipped:** [`ripgrep/config`](ripgrep/config) — opinionated
defaults plus commented-out power-user options.

**The setup gotcha:** Unlike `bat`, ripgrep does NOT auto-discover its
config file. You must set `RIPGREP_CONFIG_PATH` in your shell env:

```zsh
# In ~/.zshenv (or .profile for bash):
export RIPGREP_CONFIG_PATH="$HOME/.config/ripgrep/config"
```

Without that, `rg` reads zero config and uses pure defaults. Easy to
miss; the first sign is "my smart-case isn't working."

**The aliasing question:** `grep` is NOT aliased to `rg` in this repo.
Their flag conventions diverge enough that scripts break. Aliases for
common recursive searches are fine, though:

```zsh
# Alias for "the search I actually want most of the time"
alias rgi='rg --no-ignore --hidden'   # search everything, .gitignore be damned
```

**Common usage:**

```bash
rg 'pattern'                    # search current dir recursively
rg 'pattern' path/              # search a specific path
rg -l 'pattern'                 # list files containing match (no line output)
rg -t py 'pattern'              # restrict to Python files
rg 'pattern' --type-not test    # exclude test files
rg -A 3 -B 3 'pattern'          # 3 lines of context on each side
```

---

## fzf — fuzzy finder for everything

`fzf` is the tool that, once installed, you wonder how you lived
without. It's a general-purpose fuzzy finder that pipes work seamlessly
into and out of. The shell integration gives you Ctrl-T (paste files),
Ctrl-R (history search), Alt-C (cd to dir) — and from there you can
build arbitrarily complex workflows.

![fzf Ctrl-R reverse-history search open, showing the query, the match counter, and a highlighted selection among fuzzy-matched history entries](../assets/cli-tools/fzf-ctrlr.png)

**Why it's transformative:**

- Ctrl-R history search becomes fuzzy + multi-line + previewable
- Fast: handles 100k+ items without lag
- Preview windows: see file contents, command output, git diffs as you
  navigate
- Pipes naturally: any command that emits lines can be fuzzy-filtered

**Config file shipped:** [`fzf-keybindings.zsh`](fzf-keybindings.zsh) —
three custom git functions (`fco`, `flog`, `fga`) on top of fzf's
built-in integration. Source it from `.zshrc`.

**Installation note:** fzf has two install steps. The package installs
the binary; a separate script (run once) installs the shell integration
(keybindings + completion). Don't skip the second step:

```bash
# macOS (Homebrew):
brew install fzf
$(brew --prefix)/opt/fzf/install   # follow prompts

# Debian/Ubuntu:
apt install fzf
# Keybindings + completion auto-loaded on most distros; if not:
source /usr/share/doc/fzf/examples/key-bindings.zsh
source /usr/share/doc/fzf/examples/completion.zsh
```

**The three custom functions** (in `fzf-keybindings.zsh`):

- `fco` — fuzzy git checkout (including remote branches)
- `flog` — fuzzy git log browser with diff preview
- `fga` — fuzzy git add (multi-select staging)

See the file's header comments for full usage docs.

---

## zoxide — `cd` with memory

`zoxide` learns which directories you visit most and lets you jump to
them by partial name. After a week of use you'll never type a full path
again.

**Why it's better than `cd`:**

- Remembers your visit frequency + recency
- Jump by partial match: `z proj` finds `~/Projects/some-name/`
- Interactive picker via `zi` when matches are ambiguous (uses fzf)
- Works alongside `cd`, not as a replacement

**Setup** (this line is already in this repo's `shell/zshrc`):

```zsh
eval "$(zoxide init zsh --cmd cd)"
```

That `--cmd cd` flag makes `cd` itself smart — `cd proj` works like
`z proj`. Some prefer keeping them separate (`cd` for literal paths,
`z` for fuzzy); change `--cmd cd` to omit it if you want the split.

**Common usage:**

```bash
cd proj          # jumps to most-visited matching directory
cd ~/specific    # literal cd still works for actual paths
zi               # interactive picker if you have many matches
zoxide query --list   # show your jump database
```

---

## delta — git diff that doesn't make your eyes bleed

`delta` is a pager for `git diff`, `git show`, and `git log -p` output.
Side-by-side mode, syntax highlighting, line numbers, file rename
detection — all the things GitHub's diff view has, in your terminal.

**Why it's better than the default git pager:**

- Syntax highlighting in diffs (not just `+` and `-` colors)
- Side-by-side or unified view (configurable)
- Line numbers
- File rename detection (instead of "deleted A, added B")
- Configurable via gitconfig only — no separate config file needed

**Configuration:** Lives in [`git/gitconfig`](../git/gitconfig) — search
for `[core] pager` and `[delta]` sections. Once set, every `git diff`,
`git show`, `git log -p` uses delta automatically.

**No alias needed** — delta hooks into git directly via the
`[core] pager = delta` setting.

---

## htop, procs — process viewers

Two tools, same goal: show running processes more usefully than `ps`
and `top`.

**htop** is the classic upgrade from `top` — colorized, scrollable,
process tree view, kill-by-pointing, on every Unix distribution.

**procs** is a Rust-based modern alternative with prettier output, tree
mode, and TCP/UDP port info inline. Newer, less universally available.

**Why use both?** htop is for interactive monitoring (watching what's
happening live). procs is for piping into other commands or scripts
where you want clean colorized output for a single snapshot.

**Common usage:**

```bash
htop                # interactive process viewer (full-screen)
htop -u $USER       # filter to your own processes

procs               # nicer ps with port info
procs --tree        # process tree
procs python        # filter by name (regex)
procs --watch       # like top, but with procs's output
```

---

## VS Code — recommended extensions

This section's not about a CLI tool, but editor tooling is part of the
same daily-driver story. The repo ships a short opinionated extension
list — 8 entries — covering the universally-useful baseline. Anything
stack-specific (Rust, Go, C/C++, Java tooling) is your call.

**File shipped:** [`vscode-extensions.txt`](vscode-extensions.txt)

**The 8 in brief:**

| Extension | What it does |
|-----------|--------------|
| `ms-python.python` | Python language support (Pylance + Debugger auto-install) |
| `dbaeumer.vscode-eslint` | JS/TS linting |
| `esbenp.prettier-vscode` | Multi-language formatter |
| `EditorConfig.EditorConfig` | Respects per-project `.editorconfig` files |
| `usernamehw.errorlens` | Inline error/warning display |
| `eamodio.gitlens` | Inline git blame + history |
| `ms-azuretools.vscode-containers` | Container Tools (Docker/Podman) |
| `ms-vscode-remote.remote-containers` | Dev Containers (open folder inside container) |

**Install all at once:**

```bash
grep -v '^#' vscode-extensions.txt | grep -v '^$' \
    | xargs -L1 code --install-extension
```

**Why these 8 and not more:** the same scope discipline the CLI tools
follow — each entry has to earn long-term retention on a universally-
useful basis, not "I like it." Personal favorites (themes, icon packs,
AI assistants, language-specific servers) belong in your own list, not
a public recommendation.

**A note on the Docker / Container Tools transition:** Microsoft renamed
and re-architected the Docker extension in 2025. The old
`ms-azuretools.vscode-docker` is now an extension-pack wrapper that
just pulls in `ms-azuretools.vscode-containers`. Either ID works today,
but the new one is canonical going forward and adds Podman support.

---

## Aliasing footgun

This recurs across `bat`, `fd`, `ripgrep`. The temptation is to alias
the old name to the new tool:

```zsh
# DON'T do these. They break scripts.
alias cat='bat'
alias find='fd'
alias grep='rg'
```

**Why it breaks:**

- `cat -n file` works. `bat -n` does something different (cache rebuild).
- `find . -type f -name '*.py'` works. `fd . -type f -name '*.py'` is
  invalid syntax (fd uses `--type file --extension py`).
- `grep -r pattern .` works. `rg -r pattern .` interprets `-r` as
  "replacement string for capture groups."

Scripts you write today calling `find` still call `find`. Scripts other
people share with you call `find`. Aliasing breaks them silently — the
command runs, the output looks plausible, but the result is wrong.

**The discipline:**

- Use modern tools directly when you want their UX (`bat file.py`)
- Leave the POSIX tools alone for scripting and compatibility
- If you want a one-character alias, invent a new name: `alias c='bat'`
  works without shadowing.

This repo's `shell/zshrc` follows this rule strictly — the aliases that
*are* shipped (like `ll='eza -lah ...'`) only override patterns used in
human-interactive sessions, never the bare command name that scripts
depend on.

---

## What's NOT in this section (and why)

| Tool | Reason for exclusion |
|------|---------------------|
| `exa` | Unmaintained — superseded by `eza`. |
| `thefuck` | Project dormant since 2022. Recommending in 2026 ages badly. |
| `tldr` / `cheat` | Useful but personal-preference; not config-worthy. |
| `tre` | Niche; `eza --tree` covers the same ground. |
| `dust` | Useful (`du` replacement) but rarely the daily-driver; out for scope. |
| `bottom` (`btm`) | htop alternative; user's preference is htop + procs. |
| `glances` | Heavier than htop; Python-dependent. Personal-fleet tool, not a general recommendation. |
| `jq` / `yq` | Not "modern replacements" — they're their own category. Worth their own section if this repo ever grows one. |

---

## Cross-references

- [`shell/`](../shell/) — where the aliases for these tools are defined
- [`git/`](../git/) — where `delta` is configured
- [`packages/`](../packages/) — Brewfile and apt list ship these tools

---

**Closing note:** Every tool here has been daily-driven for at least a
year. The list is short on purpose. If a tool you love isn't here, it
might be a great tool — just not one that earned long-term retention in
this specific workflow. Adopt what fits; ignore what doesn't.
