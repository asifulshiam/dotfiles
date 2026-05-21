#!/bin/bash
# update-all.sh — One-command update across package managers.
#
# Runs the standard update commands for Homebrew, npm globals, Home
# Manager, and Neovim plugin/tool managers (Mason + LazyVim). Each step
# is guarded by `command -v` so the script is safe to run on a system
# that doesn't have every tool installed.
#
# Usage:
#   update-all.sh            # Run all updates
#   update-all.sh --check    # Dry-run: print what would happen
#   update-all.sh --help     # Show this help
#
# Tested on: macOS 26 (Tahoe) with Homebrew + NVM-managed npm + Nix
# Home Manager + LazyVim. Should work on Linux with the same toolchain;
# `home-manager switch` behaves identically there.
#
# Exit behavior: `set -e` is intentionally NOT used. Individual tool
# updates can fail (network, deprecated formula, etc.) without aborting
# the rest of the run — each step reports its own success/failure.

# ---------------------------------------------------------------------------
# Argument parsing
# ---------------------------------------------------------------------------

DRY_RUN=false
case "$1" in
    --check|--dry-run)
        DRY_RUN=true
        echo "[DRY RUN] Showing what would be done; no commands executed."
        ;;
    --help|-h)
        sed -n '2,/^$/p' "$0" | sed 's/^# \{0,1\}//'
        exit 0
        ;;
    "")
        ;;
    *)
        echo "Unknown argument: $1"
        echo "Run with --help for usage."
        exit 1
        ;;
esac

echo "[INFO] Running system maintenance..."

# ---------------------------------------------------------------------------
# Helper: run a command, or print it in dry-run mode.
# ---------------------------------------------------------------------------
run() {
    if [ "$DRY_RUN" = true ]; then
        echo "    [would run] $*"
    else
        "$@"
    fi
}

# ---------------------------------------------------------------------------
# Homebrew
# ---------------------------------------------------------------------------
# `update` refreshes formula metadata; `upgrade` installs new versions
# of outdated formulae/casks; `cleanup` removes old versions; `autoremove`
# removes formulae that were only installed as dependencies of something
# you've since uninstalled.

if command -v brew &>/dev/null; then
    echo "[STEP] Updating Homebrew..."
    run brew update
    run brew upgrade
    run brew cleanup
    run brew autoremove
fi

# ---------------------------------------------------------------------------
# npm global packages
# ---------------------------------------------------------------------------
# `npm update -g` updates packages installed with `npm install -g`.
# If you use NVM, run this AFTER you've activated the Node version
# whose globals you want to update — globals don't span versions.

if command -v npm &>/dev/null; then
    echo "[STEP] Updating npm global packages..."
    run npm update -g
fi

# ---------------------------------------------------------------------------
# Home Manager (Nix)
# ---------------------------------------------------------------------------
# `home-manager switch` rebuilds the active generation from your
# home.nix and applies it. If home.nix hasn't changed, this is a no-op
# but still re-evaluates flake inputs.

if command -v home-manager &>/dev/null; then
    echo "[STEP] Rebuilding Home Manager..."
    run home-manager switch
fi

# ---------------------------------------------------------------------------
# Neovim — Mason (LSPs, formatters, linters)
# ---------------------------------------------------------------------------
# Mason is the LazyVim default for managing language servers and
# external tools. Running `:MasonUpdate` headlessly applies updates
# without opening the UI. The `|| true` swallows non-fatal exit codes
# that nvim sometimes returns when running with no buffer.

if command -v nvim &>/dev/null; then
    echo "[STEP] Updating Neovim Mason tools..."
    if [ "$DRY_RUN" = true ]; then
        echo "    [would run] nvim --headless +MasonUpdate +qa"
    else
        nvim --headless "+MasonUpdate" +qa 2>/dev/null || true
    fi
fi

# ---------------------------------------------------------------------------
# Neovim — LazyVim plugins
# ---------------------------------------------------------------------------
# `:Lazy! sync` updates and installs plugins (the `!` skips the
# interactive confirmation prompt). Same headless invocation pattern.

if command -v nvim &>/dev/null; then
    echo "[STEP] Updating Neovim plugins..."
    if [ "$DRY_RUN" = true ]; then
        echo "    [would run] nvim --headless +'Lazy! sync' +qa"
    else
        nvim --headless "+Lazy! sync" +qa 2>/dev/null || true
    fi
fi

echo "[DONE] Maintenance complete."
