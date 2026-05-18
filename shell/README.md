# shell/

Five files that turn a fresh zsh into a fast, readable, opinionated shell. Sourced in the order zsh wants them sourced — not the order most tutorials suggest.

## What's here

| File | Loaded when | What it does |
|------|-------------|--------------|
| `zshenv` | Every shell (interactive, scripts, GUI apps via shell) | Environment variables only — `EDITOR`, `JAVA_HOME`, history sizes, FZF defaults |
| `zprofile` | Login shells (once per session, before `zshrc`) | Homebrew prefix vars, Nix daemon — anything GUI apps need before interactive setup |
| `zshrc` | Interactive shells only | The big one. Oh-My-Zsh, Powerlevel10k, plugins, aliases, functions, PATH, lazy-loaded NVM, conda init |
| `p10k.zsh` | Sourced from `zshrc` | Powerlevel10k prompt theme config. Trimmed + annotated — see note below |
| `macos-aliases.zsh` | Sourced from `zshrc` if `$OSTYPE` is darwin | macOS-only aliases (`showhidden`, `flushdns`) — keeps `zshrc` cross-platform |

## Why the file split matters

> **TL;DR:** zsh sources these files in a specific order. Getting confused about which file to put what in is the #1 cause of broken shells. Rule of thumb: env vars in `zshenv`, login-only stuff in `zprofile`, everything interactive in `zshrc`.

<details>
<summary>The full load order (read once, save yourself debugging time later)</summary>

For an interactive login shell (a fresh terminal window on macOS), zsh sources files in this order:

```
1. /etc/zshenv          (system-wide, you don't touch this)
2. ~/.zshenv            (your env vars — every shell sees these)
3. /etc/zprofile        (system-wide, you don't touch this)
4. ~/.zprofile          (your login-shell setup — runs once)
5. /etc/zshrc           (system-wide, you don't touch this)
6. ~/.zshrc             (your interactive setup — the big one)
7. /etc/zlogin          (system-wide, you don't touch this)
8. ~/.zlogin            (rarely used — most people skip this file)
```

**The trap:** `zshenv` runs for *every* shell, including non-interactive ones spawned by GUI apps, cron jobs, and editor subshells. If you put expensive things in `zshenv` (like sourcing conda, NVM, or large completion files), every `git commit` from VS Code waits for them. That's why `zshenv` here is minimal — just exports.

**The other trap:** `zprofile` runs *before* `zshrc`, not after. If you set `PATH` in `zprofile` and then rebuild it in `zshrc`, the `zprofile` work is wasted. Pick one place to manage PATH. This repo manages PATH in `zshrc` (interactive only — GUI apps that need Homebrew get the prefix vars set in `zprofile` instead, without PATH manipulation).

</details>

## Opinionated choices

### Lazy-loaded NVM

NVM out of the box is one of the slowest pieces of software you can put in your shell. It sources ~1000 lines of bash on every shell startup, even if you never touch Node in that session.

The `zshrc` here defers it: the first time you call `nvm`, `node`, `npm`, or `npx`, *that call* triggers the NVM source. Subsequent calls are normal-speed. Cold-shell startup drops from ~800ms to ~150ms on a typical setup.

The pattern is four wrapper functions (in `zshrc`) that all share the same logic: unset themselves, source NVM, then call the real command. Look for the `NVM (Node Version Manager) - Lazy Load` section.

### Conda without PATH hijacking

The default `conda init zsh` block prepends conda's bin to PATH on every shell startup. If you have multiple PATH sources (Homebrew, `~/bin`, NVM), conda can quietly take over `python` and break tooling that expected the system or Homebrew Python.

This setup sources conda's profile script (which defines `conda activate`) but does *not* let conda touch PATH. Conda's PATH entries are placed manually in the PATH block, in the order *you* want them. `conda activate <env>` still works correctly because it temporarily modifies PATH at activation time, not at shell startup.

### Modern CLI replacements as aliases, not commands

`eza` replaces `ls`, `bat` could replace `cat`, `fd` could replace `find`. These are aliased, not symlinked or PATH-overridden, for one specific reason: **scripts and other shells don't inherit aliases**.

When you write a script using `find . -type f`, you want POSIX `find`, not `fd` (which uses different flags). When a tool you installed shells out to `cat somefile`, you want real `cat`, not `bat` with paging. Aliases only apply to your interactive typing, which is exactly where you want the modernizations.

**Notable:** `grep` is *not* aliased to `rg` here. They have different flag semantics (`-r`, `-E`, `--include`, etc.) and aliasing `grep` to `rg` will silently break muscle-memory commands. Use `rg` directly when you want ripgrep.

### Reversible safety aliases

```bash
alias rm='rm -i'
alias cp='cp -i'
alias mv='mv -i'
```

The `-i` flag prompts on overwrite/delete. People learn to spam `y<enter>` and call this useless. It isn't — it catches the one `rm *` typed in the wrong directory per year, which is enough.

If you genuinely need uninterruptible behavior in a script: use `\rm` or `/bin/rm` to bypass the alias. Don't remove the safety net.

### FZF integration

FZF is the fuzzy-finder this repo expects. Three custom git functions live in `zshrc`:

- `fco` — fuzzy `git checkout` across local + remote branches
- `flog` — fuzzy git log browser with diff preview and full-show on enter
- `fga` — fuzzy `git add` with diff preview, multi-select

These aren't novel — they're adapted from FZF's [advanced docs](https://github.com/junegunn/fzf/blob/master/ADVANCED.md). Worth typing in muscle memory; `flog` especially.

### Powerlevel10k: lean style, transient prompts, custom git formatter

The `p10k.zsh` here is a **trimmed and annotated** version of what `p10k configure` generates — not the raw output. Why:

- The raw output is ~1600 lines, ~95% boilerplate (every conceivable version-manager segment, every cloud segment, all set with `_SHOW_ON_COMMAND` guards so they're dormant unless you invoke the relevant tool). Shipping it as-is teaches nothing.
- The interesting parts — the lean style choice, the transient prompt, the custom `my_git_formatter` function showing ahead/behind/stash/conflict counts in color — are buried.

The trimmed version preserves the opinionated bits, comments why, and points at `p10k configure` if you want to regenerate from scratch.

**If you want the full machinery:** run `p10k configure` after installing Powerlevel10k, answer the wizard, and you'll get a fresh `~/.p10k.zsh`. Then copy *just* the segments you find yourself caring about into this repo's version.

## Layered dotfile-manager warning

This setup runs zsh *and* Home Manager (Nix) side-by-side. Home Manager generates a `~/.config/home-manager/aliases.sh` that the `zshrc` sources at the very end.

**This is a footgun.** Whichever file is sourced *last* wins. If you have `alias ll='eza -lah'` in `zshrc` and `alias ll='eza -l'` in `aliases.sh`, your actual `ll` is the second one — even though the first looks like the canonical definition.

This repo's `zshrc` does **not** include the Home Manager source line. If you adopt Home Manager later, you'll need to add it yourself — and audit the overlap. See `docs/shell-load-order.md` for the full discussion.

## Installation

Assuming you've cloned this repo to `~/dotfiles`:

```bash
# Back up your existing zsh files first (reversible-over-clever)
mv ~/.zshrc ~/.zshrc.before-dotfiles 2>/dev/null
mv ~/.zshenv ~/.zshenv.before-dotfiles 2>/dev/null
mv ~/.zprofile ~/.zprofile.before-dotfiles 2>/dev/null
mv ~/.p10k.zsh ~/.p10k.zsh.before-dotfiles 2>/dev/null

# Symlink (or copy, if you don't want updates to flow through automatically)
ln -s ~/dotfiles/shell/zshrc ~/.zshrc
ln -s ~/dotfiles/shell/zshenv ~/.zshenv
ln -s ~/dotfiles/shell/zprofile ~/.zprofile
ln -s ~/dotfiles/shell/p10k.zsh ~/.p10k.zsh

# macOS only: enable the macOS-specific aliases helper
mkdir -p ~/.config/shell
ln -s ~/dotfiles/shell/macos-aliases.zsh ~/.config/shell/macos-aliases.zsh

# Reload
exec zsh
```

**Prereqs for this `zshrc` to work without errors:**

- **zsh 5.1+** (macOS ships this since Catalina; on Linux: `apt install zsh` / `dnf install zsh`)
- **Oh-My-Zsh** — see [its installer](https://github.com/ohmyzsh/ohmyzsh#basic-installation)
- **Powerlevel10k** — `git clone --depth=1 https://github.com/romkatv/powerlevel10k.git ${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/themes/powerlevel10k`
- **A Nerd Font** in your terminal — without one, the p10k icons render as boxes. [Pick one here](https://www.nerdfonts.com/font-downloads); MesloLGS NF is the p10k-recommended default.
- **`eza`, `bat`, `fd`, `fzf`, `procs`, `htop`, `zoxide`** — install via the `packages/` Brewfile or `apt-packages.txt`
- **Plugins:** `zsh-autosuggestions` and `zsh-syntax-highlighting` need to be cloned into `$ZSH_CUSTOM/plugins/`. See Oh-My-Zsh's [plugin docs](https://github.com/ohmyzsh/ohmyzsh/wiki/External-plugins).

If you're missing any of these, `zshrc` will print errors on startup but won't break — the `[[ -f ... ]] && source` pattern means missing optional files are no-ops, not failures.

## Tested on

- macOS Sequoia 15.x, zsh 5.9 — primary target
- Ubuntu 24.04 LTS, zsh 5.9 — most features work; macOS-only sections are guarded by `$OSTYPE` checks

## What's not here

- **iTerm2 color schemes** — iTerm2 manages these in its own GUI/plist, not in dotfiles
- **`fzf-tab`** — the menu-replacement plugin, considered but not adopted. If you like Oh-My-Zsh's default completion menu, leave it alone
- **Vi keybindings** — this repo sticks with default emacs-mode keybindings; opinionated but boring choice

If you want any of these, this is the wrong dotfiles repo — but the load-order discussion in `docs/shell-load-order.md` is still useful.
