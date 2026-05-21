#!/bin/bash
# check_system.sh — Quick health check for a macOS dev environment.
#
# Reports core tool versions, package counts, PATH priority, critical
# directories, shell configs, and Home Manager state. Read-only —
# nothing is modified.
#
# Tested on: macOS 26 (Tahoe) with zsh + Homebrew + Miniconda + NVM +
# Nix (Home Manager). Sections degrade gracefully when an optional tool
# is missing (Nix, Home Manager, VMs) — output shows "⊘ not installed"
# rather than failing.
#
# Run with: bash check_system.sh   (or chmod +x and invoke directly)

echo "=== SYSTEM CHECK ==="
echo ""

# ---------------------------------------------------------------------------
# Core tool versions
# ---------------------------------------------------------------------------
# Compare against your own expected versions — drift is normal between runs
# but a sudden version jump can hint at an unintended brew upgrade.

echo "--- Core Versions ---"
echo "Python: $(python3 --version 2>&1)"

if command -v conda &>/dev/null; then
    echo "Conda: $(conda --version)"
else
    echo "Conda: ⊘ not installed"
fi

# NVM is sourced lazily — load it here so `node --version` works in a
# non-interactive subshell.
if [ -s "$HOME/.nvm/nvm.sh" ]; then
    # shellcheck disable=SC1091
    source "$HOME/.nvm/nvm.sh"
fi

if command -v node &>/dev/null; then
    echo "Node: $(node --version)"
else
    echo "Node: ⊘ not installed"
fi

echo "Git: $(git --version)"

if command -v brew &>/dev/null; then
    echo "Homebrew: $(brew --version | head -1)"
else
    echo "Homebrew: ⊘ not installed"
fi

if command -v rustc &>/dev/null; then
    echo "Rust: $(rustc --version)"
fi

if command -v nvim &>/dev/null; then
    echo "Neovim: $(nvim --version | head -1)"
fi
echo ""

# ---------------------------------------------------------------------------
# Package counts
# ---------------------------------------------------------------------------
# Useful for catching unexpected installs. If your conda env count
# suddenly jumps, something created an env you didn't notice.

echo "--- Package Counts ---"
if command -v conda &>/dev/null; then
    echo "Conda envs: $(conda env list | grep -v '^#' | grep -v '^$' | wc -l | tr -d ' ')"
fi
if command -v brew &>/dev/null; then
    echo "Brew formulae: $(brew list --formula | wc -l | tr -d ' ')"
    echo "Brew casks: $(brew list --cask | wc -l | tr -d ' ')"
fi
if command -v yadm &>/dev/null; then
    echo "YADM tracked: $(yadm list 2>/dev/null | wc -l | tr -d ' ')"
fi
if command -v code &>/dev/null; then
    echo "VS Code extensions: $(code --list-extensions 2>/dev/null | wc -l | tr -d ' ')"
fi
echo ""

# ---------------------------------------------------------------------------
# Conda environments — with active env highlighted
# ---------------------------------------------------------------------------

if command -v conda &>/dev/null; then
    echo "--- Conda Environments ---"
    conda env list | grep -v '^#' | awk 'NF {print $1}'
    if [ -n "$CONDA_DEFAULT_ENV" ]; then
        echo ""
        echo "Active: $CONDA_DEFAULT_ENV"
    fi
    echo ""
fi

# ---------------------------------------------------------------------------
# PATH priority — first 10 entries
# ---------------------------------------------------------------------------
# Your personal bin directory should appear first if you keep custom
# scripts there. Conda's active env directory will appear at position 1
# while an env is active.

echo "--- PATH Priority (first 10) ---"
echo "$PATH" | tr ':' '\n' | head -10 | nl
echo ""

# ---------------------------------------------------------------------------
# Critical directories
# ---------------------------------------------------------------------------
# Adjust this list to match your own layout. The entries below assume
# you keep code in ~/Projects/ and use Miniconda + Home Manager.

echo "--- Critical Directories ---"
[ -d "$HOME/bin" ] && echo "✅ ~/bin exists" || echo "⊘ ~/bin missing (optional)"
[ -d "$HOME/Projects" ] && echo "✅ ~/Projects exists" || echo "⊘ ~/Projects missing (optional)"
[ -d "$HOME/miniconda3" ] && echo "✅ ~/miniconda3 exists" || echo "⊘ ~/miniconda3 missing"
[ -d "$HOME/.config/home-manager" ] && echo "✅ ~/.config/home-manager exists" || echo "⊘ ~/.config/home-manager missing (Nix optional)"
echo ""

# ---------------------------------------------------------------------------
# Nix Store mount status
# ---------------------------------------------------------------------------
# macOS-specific footgun: when Nix is installed via the Determinate
# Systems installer on Apple Silicon, the /nix directory is an APFS
# volume that can fail to mount after a restart — Home Manager aliases
# silently stop working until you remount with:
#     sudo diskutil mount "Nix Store"
# If you don't use Nix, this section is informational only.

if command -v nix &>/dev/null || [ -d /nix ]; then
    echo "--- Nix Store ---"
    if mount | grep -q "/nix"; then
        echo "✅ Nix Store mounted"
    else
        echo "❌ Nix Store NOT mounted (run: sudo diskutil mount 'Nix Store')"
    fi
    echo ""
fi

# ---------------------------------------------------------------------------
# YADM tracked files (optional)
# ---------------------------------------------------------------------------
# Only shown if YADM is your dotfile manager. If you use Stow, chezmoi,
# bare-git repo, or none of the above, skip this section.

if command -v yadm &>/dev/null; then
    echo "--- YADM Tracked Files ---"
    yadm list 2>/dev/null
    echo ""
fi

# ---------------------------------------------------------------------------
# Storage
# ---------------------------------------------------------------------------

echo "--- Storage ---"
df -h / | tail -1
echo ""

# ---------------------------------------------------------------------------
# Git config
# ---------------------------------------------------------------------------
# Note: `git config --get` reads the effective merged config across
# system / global / local scopes. If you use Home Manager and want to
# see the source of a value, use:
#     git config --list --show-origin | grep user.name

echo "--- Git Config ---"
echo "User:  $(git config --get user.name)"
echo "Email: $(git config --get user.email)"
echo ""

# ---------------------------------------------------------------------------
# Shell configs
# ---------------------------------------------------------------------------

echo "--- Shell Configs ---"
[ -f "$HOME/.zshrc" ] && echo "✅ .zshrc exists ($(wc -l < "$HOME/.zshrc") lines)" || echo "❌ .zshrc missing"
[ -f "$HOME/.zshenv" ] && echo "✅ .zshenv exists" || echo "⊘ .zshenv missing (optional)"
[ -f "$HOME/.zprofile" ] && echo "✅ .zprofile exists" || echo "⊘ .zprofile missing (optional)"
[ -f "$HOME/.p10k.zsh" ] && echo "✅ .p10k.zsh exists" || echo "⊘ .p10k.zsh missing (Powerlevel10k optional)"
echo ""

# ---------------------------------------------------------------------------
# Home Manager (optional)
# ---------------------------------------------------------------------------

if [ -d "$HOME/.config/home-manager" ]; then
    echo "--- Home Manager ---"
    [ -f "$HOME/.config/home-manager/home.nix" ] && echo "✅ home.nix exists" || echo "❌ home.nix missing"
    [ -f "$HOME/.config/home-manager/aliases.sh" ] && echo "✅ aliases.sh exists" || echo "❌ aliases.sh missing"
    echo ""
fi

# ---------------------------------------------------------------------------
# Virtual Machines (optional)
# ---------------------------------------------------------------------------
# Common locations for VMware Fusion and UTM. Skip if you don't run VMs.

VMWARE_COUNT=$(ls -d "$HOME/Virtual Machines.localized"/*.vmwarevm 2>/dev/null | wc -l | tr -d ' ')
UTM_COUNT=$(ls -d "$HOME/Library/Containers/com.utmapp.UTM/Data/Documents"/*.utm 2>/dev/null | wc -l | tr -d ' ')
if [ "$VMWARE_COUNT" -gt 0 ] || [ "$UTM_COUNT" -gt 0 ]; then
    echo "--- Virtual Machines ---"
    [ "$VMWARE_COUNT" -gt 0 ] && echo "VMware VMs: $VMWARE_COUNT"
    [ "$UTM_COUNT" -gt 0 ] && echo "UTM VMs: $UTM_COUNT"
    echo ""
fi

# ---------------------------------------------------------------------------
# Critical scripts
# ---------------------------------------------------------------------------
# Adjust to point at whichever helper scripts you keep in ~/bin.

echo "--- Critical Scripts ---"
[ -x "$HOME/bin/update-all" ] && echo "✅ update-all executable" || echo "⊘ update-all not installed (see scripts/README.md)"
echo ""

# ---------------------------------------------------------------------------
# Alias sanity check
# ---------------------------------------------------------------------------
# `grep` and `du` should NOT be aliased — flag conventions differ
# between GNU grep and ripgrep, between GNU du and dust. Scripts that
# call `grep -E` or `du -sh` will break silently if these are aliased.
# See cli-tools/README.md "Aliasing Footgun" section for the long form.

echo "--- Alias Check ---"
alias grep &>/dev/null && echo "❌ grep is aliased (should NOT be — flag conventions differ from rg)" || echo "✅ grep not aliased"
alias du &>/dev/null && echo "❌ du is aliased (should NOT be — flag conventions differ from dust)" || echo "✅ du not aliased"
echo ""

# ---------------------------------------------------------------------------
# System health
# ---------------------------------------------------------------------------

echo "--- System Health ---"
echo "Uptime:  $(uptime | awk '{print $3,$4}' | sed 's/,//')"
BATT_PCT=$(pmset -g batt | grep -o '[0-9]*%' | head -1)
BATT_CYC=$(system_profiler SPPowerDataType 2>/dev/null | awk '/Cycle Count/{print $3}')
if [ -n "$BATT_PCT" ]; then
    echo "Battery: $BATT_PCT ($BATT_CYC cycles)"
fi
echo ""

echo "=== CHECK COMPLETE ==="
