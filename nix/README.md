# nix/ — Nix + Home Manager (optional, cross-platform polish)

> **TL;DR:** Home Manager turns "dotfile management" into "edit one file, run one command, get an identical setup on every machine." It's powerful, cross-platform, and overkill for most setups. **Skip this section if** you have one machine, you're happy with Homebrew/apt for tools, and your shell files are managed elsewhere (YADM, GNU Stow, symlinks — any of them work fine). **Stay if** you maintain two-plus machines, do clean reinstalls more than once a year, or want declarative dev environments for a team. Nix is the deep cut — worth it for the right workflow, friction for the wrong one.

The single example in this directory — `home.nix.example` — is a structural skeleton. It demonstrates *what* Home Manager can manage and *how* the config is shaped, not a copy-paste-and-run config.

---

## When Home Manager pays for itself

| You have… | Home Manager helps if… |
|-----------|------------------------|
| One machine you rarely reinstall | Probably overkill — Homebrew + a shell-files setup is simpler. |
| Two-plus machines (e.g., laptop + workstation, macOS + Linux VM) | YES — single source of truth for git config, env vars, tool configs. |
| A team that wants reproducible dev environments | YES — `home.nix` checked into the team repo means `home-manager switch` gives every dev identical tooling. |
| Frequent fresh-install / VM-rebuild workflow | YES — `home-manager switch` brings everything back from one file. |
| Just curious about Nix | Try a Linux VM first. macOS + Nix has more sharp edges than Linux + Nix. |

---

## Install

### macOS (standalone Home Manager, no nix-darwin)

```bash
# Install Nix (multi-user install)
sh <(curl -L https://nixos.org/nix/install) --daemon

# After restart / `source /etc/zshrc`, install Home Manager:
nix run home-manager/master -- init --switch
```

The standalone install path is the easiest cross-platform option. nix-darwin adds system-level macOS management (defaults, launchd, etc.) — out of scope for this repo, and not needed for dotfile management.

### Linux

```bash
# Install Nix (single-user install works fine on Linux)
sh <(curl -L https://nixos.org/nix/install) --no-daemon

# Install Home Manager:
nix run home-manager/master -- init --switch
```

NixOS users already have Home Manager available as a system module — different install path, same config syntax. See the Home Manager manual.

### Apply this example

```bash
# Copy this example to where Home Manager looks for it:
mkdir -p ~/.config/home-manager
cp home.nix.example ~/.config/home-manager/home.nix

# Edit it — replace `your-username`, `you@example.com`, SSH paths:
$EDITOR ~/.config/home-manager/home.nix

# Build and switch:
home-manager switch
```

If `home-manager switch` errors, the message usually points at the exact line. Fix and re-run — Nix won't apply a broken config, your previous generation stays active.

---

## The load-order footgun (read this before adopting)

This is the single most important thing in this section. Skipping it leads to "why is my alias not working" debugging sessions that take longer than they should.

### What happens

When you write aliases in `home.nix` via `home.file."...aliases.sh".text = ''…'';` (as in the example), Home Manager generates a file at a Nix store path and symlinks it to `~/.config/home-manager/aliases.sh`. For those aliases to actually exist in your shell, **you must source that file from your `.zshrc`**:

```bash
# At the END of ~/.zshrc:
[[ -f ~/.config/home-manager/aliases.sh ]] && source ~/.config/home-manager/aliases.sh
```

That `source` line MUST come after any other alias definitions in `.zshrc`. Because shell aliases follow last-definition-wins, **the file you source last is the file that wins**.

### Why this matters in practice

Say your `.zshrc` defines:

```bash
alias ll='ls -la'
```

…and your `home.nix` declares:

```nix
alias ll='eza --icons --group-directories-first -l'
```

If `.zshrc` sources `aliases.sh` at the end, you get the **eza version** (Home Manager wins).
If `.zshrc` sources `aliases.sh` near the top and then redefines `ll` further down, you get the **ls -la version** (the later `.zshrc` line wins).
If `.zshrc` never sources `aliases.sh`, you get the **ls -la version** AND the Home Manager declaration silently has no effect.

The third case is the silent failure mode. `home-manager switch` will report success, the file will exist on disk, and the alias will not work. There's no error — just absence.

### The discipline

1. **Source `aliases.sh` exactly once, at the bottom of `.zshrc`** (or whichever shell rc you use).
2. **Pick one source of truth per alias.** Either define it in `.zshrc` OR in `home.nix`. Not both. If both, expect to forget which one is winning a year from now.
3. **When debugging, run `type <aliasname>` first.** Zsh tells you which definition is active and where it came from. This catches "I edited the wrong file" in three seconds.

### Bonus footgun — `~/.gitconfig` shadows Home Manager's git output

Home Manager writes git config to `~/.config/git/config`. Git also reads `~/.gitconfig` if it exists. Both files apply, with `~/.gitconfig` winning where keys overlap. If you adopted Home Manager AFTER already using git for years, your old `~/.gitconfig` is still there — and silently overriding parts of `home.nix`.

Check with:

```bash
git config --list --show-origin | grep <key>
```

If you see both `~/.config/git/config` AND `~/.gitconfig` showing the same key, decide which one wins and delete the loser. Same shape as the alias problem: declarative-config tool + leftover imperative file = quiet shadowing.

---

## What's in scope here, and what isn't

This section ships **one example file**. It deliberately does not ship:

- A full `flake.nix` (flakes are still officially experimental; the standalone install path doesn't require them)
- nix-darwin configuration (macOS system-level — different tool, different scope)
- NixOS configuration (system-level Linux — different tool, different scope)
- A package list (see `home.packages` in the example for why — most tools belong in Homebrew/apt, not in Home Manager)
- direnv setup beyond the commented-out block (uncomment and `home-manager switch` after installing — that's the whole story)

For anything beyond what's here, the [Home Manager manual](https://nix-community.github.io/home-manager/) is the authoritative reference.
