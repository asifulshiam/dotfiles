# scripts/

Three helper scripts for keeping a macOS dev environment healthy:

- **`check_system.sh`** — read-only health check; reports versions, package counts, PATH order, and the state of optional tools.
- **`safe_cleanup.sh`** — interactive cache cleanup and stale-file organizer; nothing destructive runs without a y/n confirmation.
- **`update-all.sh`** — one-command update across Homebrew, npm globals, Home Manager, and Neovim tooling.

All three are written for the macOS toolchain documented in this repo (zsh + Homebrew + Miniconda + NVM + optional Nix/Home Manager). They degrade gracefully when an optional tool is missing — sections report `⊘ not installed` rather than erroring. See the main README's `Tested on` section for specific OS versions covered.

---

## TL;DR

```bash
# One-time install: put them somewhere on your PATH
mkdir -p ~/bin
cp scripts/check_system.sh  ~/bin/check_system
cp scripts/safe_cleanup.sh  ~/bin/safe_cleanup
cp scripts/update-all.sh    ~/bin/update-all
chmod +x ~/bin/check_system ~/bin/safe_cleanup ~/bin/update-all

# Daily use
check_system          # 2-second read-only sanity check
safe_cleanup          # ~1 minute interactive cleanup
update-all            # ~5-10 minutes of brew/npm/nix updates
update-all --check    # Dry-run: show what would happen
```

`~/bin` should be the first entry in your PATH (see `docs/path-management.md` once it ships). If it isn't, prepend it in your `zshenv`:

```bash
export PATH="$HOME/bin:$PATH"
```

---

## When to run each

| Script | Frequency | Why |
|--------|-----------|-----|
| `check_system.sh` | After any `brew install`, conda env create, or major config edit | Confirms nothing silently shifted (package counts, PATH order, alias state) |
| `safe_cleanup.sh` | Monthly, or when storage gets tight | Conda's package cache is usually the biggest single win (2-5 GB) |
| `update-all.sh` | Weekly | Keeps Homebrew, npm globals, Home Manager generation, and Neovim plugins fresh |

---

## `check_system.sh` — what it reports

A single read-only pass through your system, grouped into sections:

![check_system.sh output showing the numbered PATH priority list, critical-directory existence checks, Nix Store mount status, and a storage snapshot](../assets/scripts/check-system-output.png)

- **Core versions** — Python, Conda, Node, Git, Homebrew, Rust, Neovim
- **Package counts** — Conda envs, Brew formulae, Brew casks, YADM-tracked files (if YADM is your dotfile manager), VS Code extensions
- **Conda environments** — full list, with the active env highlighted
- **PATH priority** — first 10 entries, numbered (catches `~/bin` slipping out of position 1)
- **Critical directories** — `~/bin`, `~/Projects`, `~/miniconda3`, `~/.config/home-manager`
- **Nix Store mount status** — the [Tahoe APFS footgun](#footnote-nix-mount) where Nix can fail to mount after restart
- **YADM tracked files** (if YADM installed)
- **Storage** — `df -h /`
- **Git config** — `user.name` and `user.email` (with a note about Home Manager's `~/.config/git/config` overlay if you use it)
- **Shell configs** — existence + line count of `.zshrc`/`.zshenv`/`.zprofile`/`.p10k.zsh`
- **Home Manager** (if installed) — `home.nix` and `aliases.sh` presence
- **Virtual Machines** (if any) — VMware + UTM VM counts
- **Critical scripts** — whether `~/bin/update-all` is in place and executable
- **Alias check** — confirms `grep` and `du` are NOT aliased (their flag conventions differ from `rg` and `dust`; aliasing breaks scripts silently)
- **System health** — uptime + battery percentage and cycle count

It does NOT touch the filesystem or run any package-manager commands beyond `--version` queries. Run it as often as you want.

### Customizing

Open the script and adjust:

- The `--- Critical Directories ---` block to match your own home-directory layout.
- The `--- Critical Scripts ---` block to point at whichever helper scripts you actually keep in `~/bin`.
- Add any additional version checks (Go, Java, etc.) in the `--- Core Versions ---` section using the same `command -v` guard pattern.

---

## `safe_cleanup.sh` — what it cleans

Three parts, each fully interactive (every action behind a y/n prompt):

### Part 1 — Cache cleanup

| Cache | Typical size | Command used |
|-------|--------------|--------------|
| Homebrew (`brew --cache`) | 1-3 GB | `brew cleanup -s` |
| Conda (`~/.conda/pkgs`) | **2-5 GB** (biggest win) | `conda clean --all -y` |
| NPM (`npm config get cache`) | 100 MB - 1 GB | `npm cache clean --force` |
| Cargo (`~/.cargo/registry`) | 500 MB - 2 GB | `rm -rf cache/ index/` |

For each cache, the script shows current size, asks y/n, and reports the bytes freed.

### Part 2 — Old config-backup files

Looks in `$HOME` for the `.backup`, `.test`, `.latest`, `.final`, and `.swp` suffix patterns that accumulate when you hand-edit shell configs (`.zshrc.backup-2024-03-15`, `.zshrc.test`, etc.). When found, it offers to move them to `~/.old_backups_YYYYMMDD/` — **archive, not delete**. You can review the archive folder later and delete it manually once you're sure nothing important got swept up.

### Part 3 — Temporary files

- **Old logs** in `$HOME` older than 30 days
- **Vim swap files** (`.*.swp`) from interrupted sessions
- **`.DS_Store` files** anywhere under `$HOME` — Finder regenerates these on demand, so deletion is safe; the recursive scan can take 10-30 seconds on a large home directory

### Design notes

- `set -e` is on — the script exits on the first uncaught error.
- Every potentially-failing call (`read`, `command -v`, `brew cleanup`, etc.) is either guarded or terminated with `|| true`.
- Part 2 uses `find -print0` + NUL-delimited arrays — safe for filenames with spaces (none expected for the patterns it matches, but cheap insurance for future additions).

---

## `update-all.sh` — what it updates

Runs the standard update commands for the package managers in this repo's stack:

1. `brew update && brew upgrade && brew cleanup && brew autoremove`
2. `npm update -g` (under whichever Node version is currently active — globals don't span NVM versions)
3. `home-manager switch` (no-op if `home.nix` hasn't changed)
4. `nvim --headless +MasonUpdate +qa` (LazyVim's external tool manager)
5. `nvim --headless +'Lazy! sync' +qa` (LazyVim plugin update)

Each step is guarded by `command -v` so missing tools are skipped, not errored on.

### Flags

```bash
update-all --check     # Dry-run: print each command without executing
update-all --help      # Print usage from the top-of-file comment
```

### Why not `set -e`?

Individual tool updates can fail for transient reasons — Homebrew tap returns 502, an npm package is deprecated, a Neovim plugin has a broken commit on `HEAD`. With `set -e`, the first failure aborts the whole run and you have to re-invoke. Without it, each step reports its own status and the others still run. This is the rare case where loosening strict-mode is the right call.

---

## Scope

This section covers maintenance scripts only — health check, cache cleanup, and routine updates.

Backup, restore, and installed-app inventory scripts are out of scope. Those depend too much on personal choices (archive layout, storage destination, schedule) to publish a version that works for someone else's setup. If you need one, the structure in `safe_cleanup.sh` is a reasonable starting point: interactive y/n prompts, size-before / size-after reporting, archive instead of delete.

---

## Footnote: Nix mount

<a id="footnote-nix-mount"></a>

If you install Nix on Apple Silicon macOS via the [Determinate Systems installer](https://determinate.systems/), `/nix` lives on a dedicated APFS volume named "Nix Store". On Tahoe (and earlier versions in some configurations), that volume can fail to auto-mount after a restart — Home Manager's aliases silently stop working and the `nix` command itself returns "command not found".

The fix:

```bash
sudo diskutil mount "Nix Store"
source ~/.zshrc
```

`check_system.sh` looks for `/nix` in the mount table and reports the state. If you don't use Nix at all, the script skips the section entirely.
