# `packages/` — Curated System Packages

**TL;DR:** `Brewfile.macos` for macOS, `apt-packages.txt` for Debian/Ubuntu. Every line earns its place — either via a shell alias, a script, a git workflow, or a config file shipped elsewhere in this repo.

---

## Files

| File | Purpose |
|------|---------|
| `Brewfile.macos` | Homebrew formulae + casks + `mas` for macOS |
| `apt-packages.txt` | Debian/Ubuntu equivalents — tested on Linux Mint 22.1 (Ubuntu 24.04 base) |

---

## What's in the Brewfile

### Modern CLI replacements (8)

`bat` `eza` `fd` `ripgrep` `git-delta` `dust` `procs` `zoxide`

These pay for themselves — see `cli-tools/README.md` for the per-tool writeup, recommended aliases, and the **Aliasing Footgun** discipline (why we don't blindly `alias cat=bat` etc.).

### Daily-driver tools

- **Search & navigation:** `fzf`, `tldr`, `tre-command`
- **Editors & dev tools:** `neovim`, `lazygit`, `yazi`, `direnv`
- **Git & version control:** `git`, `gh`, `git-lfs`
- **System monitoring:** `htop`, `ncdu`, `mtr`, `nmap`
- **Networking & data:** `curl`, `wget`, `httpie`, `jq`
- **Build & language tooling:** `cmake`, `gnupg`, `nvm`
- **Logs & misc utility:** `lnav`
- **macOS-only:** `mas` (Mac App Store CLI)

### Casks (3)

`iterm2`, `docker-desktop`, `obsidian`

### Toys (6, optional)

`neofetch`, `cowsay`, `fortune`, `lolcat`, `cmatrix`, `sl`

Personality, not productivity. Comment them out if you want a leaner setup.

---

## Linux users: Linuxbrew is an option

If you're on Linux and specifically want Homebrew (e.g., for version consistency across your Mac and Linux machines, or because your distro's packages are too old), Linuxbrew works.

**To use this repo's Brewfile on Linux:**

```bash
# 1. Install Linuxbrew (see https://docs.brew.sh/Homebrew-on-Linux)
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

# 2. Derive a Linux-compatible Brewfile by stripping mac-only lines
grep -vE '^(cask|mas) ' Brewfile.macos > /tmp/Brewfile.linux

# 3. Install
brew bundle --file=/tmp/Brewfile.linux
```

The `grep -v` filter drops `cask "..."` and `mas "..."` lines, leaving only formulae — which Linuxbrew handles fine.

For most Linux users, native package managers (`apt`/`dnf`/`pacman`) are the better path — they're what the OS expects, integrate with system services, and don't double-install build toolchains. See `apt-packages.txt` for the apt equivalents; names sometimes differ (`fd-find` → `fdfind`, `bat` → `batcat` on Ubuntu) and gotchas are commented inline.

---

## Usage

### macOS

```bash
# Install Homebrew (if not already installed):
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

# Install everything in Brewfile.macos:
brew bundle --file=Brewfile.macos

# Check what would be installed without installing:
brew bundle check --file=Brewfile.macos --verbose

# Clean up: remove anything NOT in the Brewfile (use with caution):
brew bundle cleanup --file=Brewfile.macos --dry-run   # preview first!
# brew bundle cleanup --file=Brewfile.macos --force   # then run if happy
```

### Debian/Ubuntu

```bash
# Update apt's package index first:
sudo apt update

# Install everything in apt-packages.txt (strips comments + blank lines):
awk '!/^[[:space:]]*#/ && NF { sub(/#.*/, ""); print $1 }' apt-packages.txt \
  | xargs sudo apt install -y
```

A handful of tools (`lazygit`, `yazi`, `dust`, `procs`) aren't in default Ubuntu repos and require alternative install paths — these are commented out in `apt-packages.txt` with the install command for each.

---

## Maintenance

The Brewfile drifts. Every `brew install` for a one-off project is a candidate for inclusion or exclusion.

1. **Quarterly review** — `diff <(brew leaves) <(grep '^brew' Brewfile.macos | awk -F'"' '{print $2}')` shows what's been added since last review. Each addition gets a yes/no: does it belong in the Brewfile, or is it project-specific?
2. **`Brewfile.current` snapshot** — `brew bundle dump --file=~/Brewfile.current` whenever a major install happens. Compare against `Brewfile.macos` before committing changes.
3. **Annual tool audit** — every line in `Brewfile.macos` gets re-justified once a year. If a tool hasn't been used in 12 months, it goes.

---

## Cross-references

- `cli-tools/README.md` — per-tool teaching writeups for the modern CLI replacements
- `shell/README.md` — where the aliases that wire these tools into daily use live
- `git/README.md` — `gh`, `git-delta`, `git-lfs` usage details
- `docs/package-manager-decision.md` (pending) — when to reach for brew/apt vs cargo vs language-specific managers
