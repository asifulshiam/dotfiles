#!/bin/bash
# safe_cleanup.sh — Interactive cache and stale-file cleanup.
#
# Three parts:
#   1. Cache cleanup (Homebrew, Conda, NPM, Cargo) — interactive y/n
#      per cache, shows size before, reports freed after.
#   2. Old config backup file organizer — moves .zshrc.backup* and
#      friends to an archive folder; doesn't delete.
#   3. Temp file cleanup — old logs, vim swaps, .DS_Store files.
#
# Design principles:
#   - Reversible over clever: Part 2 archives instead of deletes.
#   - Interactive: every action behind a y/n prompt; nothing destructive
#     runs unattended.
#   - No hidden assumptions: shows size before, freed after.
#
# Tested on: macOS 26 (Tahoe). Some commands are macOS-specific:
#   - `stat -f` (BSD) vs `stat -c` (GNU/Linux) — used in Part 2 file dating.
# Linux compatibility would need a stat-syntax swap and verification of
# `.DS_Store` (macOS-only file) handling.
#
# Run with: bash safe_cleanup.sh

# Strict error handling — exit on first error. Every potentially-failing
# branch (read prompts, command -v guards, conditional `|| true`) is
# already accounted for, so set -e is safe here.
set -e

# ---------------------------------------------------------------------------
# Color codes — used purely for terminal output legibility.
# Strip these if you pipe output to a file or non-color terminal.
# ---------------------------------------------------------------------------
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}════════════════════════════════════════${NC}"
echo -e "${BLUE}  Safe System & Cache Cleanup${NC}"
echo -e "${BLUE}════════════════════════════════════════${NC}"
echo ""

# Archive folder for old config backups (Part 2)
ARCHIVE_DIR="$HOME/.old_backups_$(date +%Y%m%d)"

# Running total of bytes freed by cache cleanups (Part 1)
TOTAL_SAVED=0

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

get_size_bytes() {
    local path="$1"
    if [ -e "$path" ]; then
        du -sk "$path" 2>/dev/null | awk '{print $1}'
    else
        echo "0"
    fi
}

format_size() {
    local kb=$1
    if [ "$kb" -ge 1048576 ]; then
        echo "$(echo "scale=2; $kb/1048576" | bc) GB"
    elif [ "$kb" -ge 1024 ]; then
        echo "$(echo "scale=2; $kb/1024" | bc) MB"
    else
        echo "${kb} KB"
    fi
}

# Prompt y/n with a default; returns 0 for yes, 1 for no.
confirm() {
    local prompt="$1"
    local reply
    read -rp "$prompt (y/n): " reply
    [[ "$reply" =~ ^[Yy]$ ]]
}

# ===========================================================================
# PART 1: Cache cleanup (safe, biggest space wins)
# ===========================================================================

echo -e "${BLUE}═══ PART 1: Cache Cleanup ═══${NC}"
echo ""

# Each cache section follows the same pattern:
#   1. Skip if the tool isn't installed.
#   2. Show current size.
#   3. Ask y/n.
#   4. Clean if confirmed; report freed.

# --- Homebrew ---
echo -e "${YELLOW}[1/4] Homebrew Cache${NC}"
if command -v brew &>/dev/null; then
    BREW_CACHE=$(brew --cache)
    if [ -d "$BREW_CACHE" ]; then
        BEFORE=$(get_size_bytes "$BREW_CACHE")
        echo "Current size: $(format_size "$BEFORE")"
        if confirm "Clean Homebrew cache?"; then
            brew cleanup -s 2>&1 | grep -E "(Removing|freed)" || true
            AFTER=$(get_size_bytes "$BREW_CACHE")
            SAVED=$((BEFORE - AFTER))
            TOTAL_SAVED=$((TOTAL_SAVED + SAVED))
            echo -e "${GREEN}✓${NC} Freed: $(format_size "$SAVED")"
        else
            echo -e "${BLUE}→${NC} Skipped"
        fi
    fi
else
    echo -e "${YELLOW}⊘${NC} Not installed"
fi
echo ""

# --- Conda ---
echo -e "${YELLOW}[2/4] Conda Cache${NC}"
if command -v conda &>/dev/null; then
    CONDA_PKGS="$HOME/.conda/pkgs"
    if [ -d "$CONDA_PKGS" ]; then
        BEFORE=$(get_size_bytes "$CONDA_PKGS")
        echo "Current size: $(format_size "$BEFORE")"
        if confirm "Clean conda cache?"; then
            conda clean --all -y 2>&1 | grep -E "freed|Removing" || true
            AFTER=$(get_size_bytes "$CONDA_PKGS")
            SAVED=$((BEFORE - AFTER))
            TOTAL_SAVED=$((TOTAL_SAVED + SAVED))
            echo -e "${GREEN}✓${NC} Freed: $(format_size "$SAVED")"
        else
            echo -e "${BLUE}→${NC} Skipped"
        fi
    fi
else
    echo -e "${YELLOW}⊘${NC} Not installed"
fi
echo ""

# --- NPM ---
echo -e "${YELLOW}[3/4] NPM Cache${NC}"
if command -v npm &>/dev/null; then
    NPM_CACHE=$(npm config get cache 2>/dev/null || echo "$HOME/.npm")
    if [ -d "$NPM_CACHE" ]; then
        BEFORE=$(get_size_bytes "$NPM_CACHE")
        echo "Current size: $(format_size "$BEFORE")"
        if confirm "Clean NPM cache?"; then
            npm cache clean --force 2>&1 | tail -3 || true
            AFTER=$(get_size_bytes "$NPM_CACHE")
            SAVED=$((BEFORE - AFTER))
            TOTAL_SAVED=$((TOTAL_SAVED + SAVED))
            echo -e "${GREEN}✓${NC} Freed: $(format_size "$SAVED")"
        else
            echo -e "${BLUE}→${NC} Skipped"
        fi
    fi
else
    echo -e "${YELLOW}⊘${NC} Not installed"
fi
echo ""

# --- Cargo ---
# Cargo doesn't have a built-in `cache clean` — removing the registry
# subdirs is the official recommendation. They re-download on next build.
echo -e "${YELLOW}[4/4] Cargo Cache${NC}"
if [ -d "$HOME/.cargo/registry" ]; then
    CARGO_CACHE="$HOME/.cargo/registry"
    BEFORE=$(get_size_bytes "$CARGO_CACHE")
    echo "Current size: $(format_size "$BEFORE")"
    if confirm "Clean Cargo cache?"; then
        rm -rf "$HOME/.cargo/registry/cache"
        rm -rf "$HOME/.cargo/registry/index"
        AFTER=$(get_size_bytes "$CARGO_CACHE")
        SAVED=$((BEFORE - AFTER))
        TOTAL_SAVED=$((TOTAL_SAVED + SAVED))
        echo -e "${GREEN}✓${NC} Freed: $(format_size "$SAVED")"
    else
        echo -e "${BLUE}→${NC} Skipped"
    fi
else
    echo -e "${YELLOW}⊘${NC} Not found"
fi
echo ""

# ===========================================================================
# PART 2: Organize old config-backup files (no deletion)
# ===========================================================================
# Looks for the .backup, .test, .latest, .final suffix patterns that
# accumulate in $HOME when you edit shell configs by hand. Archives them
# rather than deletes — you can review and delete the archive folder
# later once you're sure nothing important got swept up.

echo -e "${BLUE}═══ PART 2: Organize Old Backup Files ═══${NC}"
echo ""

# Build the file list using find with -print0 to handle any future
# filenames with spaces or special chars safely.
OLD_BACKUPS=()
while IFS= read -r -d '' file; do
    OLD_BACKUPS+=("$file")
done < <(find "$HOME" -maxdepth 1 -type f \( \
    -name ".zshrc.backup*" -o \
    -name ".zshrc.test" -o \
    -name ".zshrc.latest" -o \
    -name ".zshrc.final" -o \
    -name ".zshenv.backup*" -o \
    -name ".zshenv.latest" -o \
    -name ".zshenv.swp" -o \
    -name ".gitconfig.backup*" \
\) -print0 2>/dev/null)

if [ ${#OLD_BACKUPS[@]} -eq 0 ]; then
    echo -e "${GREEN}✓${NC} No old backup files found in home directory"
else
    echo "Found ${#OLD_BACKUPS[@]} old backup files:"
    echo ""
    for file in "${OLD_BACKUPS[@]}"; do
        size=$(get_size_bytes "$file")
        # macOS BSD stat — `-f "%Sm" -t FMT` formats modification time.
        # On Linux/GNU this would be `stat -c "%y" "$file"`.
        modified=$(stat -f "%Sm" -t "%Y-%m-%d" "$file" 2>/dev/null || echo "unknown")
        echo "  • $(basename "$file") - $modified ($(format_size "$size"))"
    done
    echo ""
    echo -e "${YELLOW}Options:${NC}"
    echo "  1) Move to archive folder: $ARCHIVE_DIR"
    echo "  2) Leave them as is"
    echo ""
    read -rp "Choose (1/2): " backup_choice

    if [ "$backup_choice" = "1" ]; then
        mkdir -p "$ARCHIVE_DIR"
        for file in "${OLD_BACKUPS[@]}"; do
            mv "$file" "$ARCHIVE_DIR/"
            echo -e "${GREEN}✓${NC} Moved: $(basename "$file")"
        done
        echo ""
        echo -e "${GREEN}Backup files archived to: $ARCHIVE_DIR${NC}"
        echo "Review them, and if everything works fine, delete the folder later."
    else
        echo -e "${BLUE}→${NC} Kept all backup files in place"
    fi
fi
echo ""

# ===========================================================================
# PART 3: Temporary file cleanup
# ===========================================================================
# Old logs (>30 days), vim swap files from interrupted sessions, and
# .DS_Store metadata files. .DS_Store is macOS-only — Finder regenerates
# them on demand, so deleting is safe.

echo -e "${BLUE}═══ PART 3: Temporary Files ═══${NC}"
echo ""

# --- Old logs (>30 days) ---
# Use find with -print0 + a NUL-delimited array. The original version of
# this script used `echo "$VAR" | grep -c .` which reports 1 for an
# empty variable (because `echo ""` produces a blank line) — the empty
# case was masked. Counting array length is unambiguous.
OLD_LOGS=()
while IFS= read -r -d '' file; do
    OLD_LOGS+=("$file")
done < <(find "$HOME" -maxdepth 1 -type f -name "*.log" -mtime +30 -print0 2>/dev/null)

if [ ${#OLD_LOGS[@]} -gt 0 ]; then
    echo "Found ${#OLD_LOGS[@]} log files older than 30 days"
    if confirm "Remove old log files?"; then
        for f in "${OLD_LOGS[@]}"; do rm -f "$f"; done
        echo -e "${GREEN}✓${NC} Removed old log files"
    else
        echo -e "${BLUE}→${NC} Skipped"
    fi
else
    echo -e "${GREEN}✓${NC} No old log files"
fi
echo ""

# --- Vim swap files ---
VIM_SWAPS=()
while IFS= read -r -d '' file; do
    VIM_SWAPS+=("$file")
done < <(find "$HOME" -maxdepth 1 -type f -name ".*.swp" -print0 2>/dev/null)

if [ ${#VIM_SWAPS[@]} -gt 0 ]; then
    echo "Found ${#VIM_SWAPS[@]} vim swap files (from interrupted sessions)"
    if confirm "Remove vim swap files?"; then
        for f in "${VIM_SWAPS[@]}"; do rm -f "$f"; done
        echo -e "${GREEN}✓${NC} Removed vim swap files"
    else
        echo -e "${BLUE}→${NC} Skipped"
    fi
else
    echo -e "${GREEN}✓${NC} No vim swap files"
fi
echo ""

# --- .DS_Store files ---
# This sweeps the entire home directory recursively. On a large $HOME
# this can take 10-30 seconds. Finder regenerates these on demand —
# deletion is safe.
DS_COUNT=$(find "$HOME" -name ".DS_Store" 2>/dev/null | wc -l | xargs)
if [ "$DS_COUNT" -gt 0 ]; then
    echo "Found $DS_COUNT .DS_Store files (macOS metadata — Finder regenerates)"
    if confirm "Remove .DS_Store files?"; then
        find "$HOME" -name ".DS_Store" -delete
        echo -e "${GREEN}✓${NC} Removed .DS_Store files"
    else
        echo -e "${BLUE}→${NC} Skipped"
    fi
else
    echo -e "${GREEN}✓${NC} No .DS_Store files"
fi
echo ""

# ===========================================================================
# Summary
# ===========================================================================

echo -e "${GREEN}════════════════════════════════════════${NC}"
echo -e "${GREEN}  Cleanup Complete${NC}"
echo -e "${GREEN}════════════════════════════════════════${NC}"
echo ""

if [ "$TOTAL_SAVED" -gt 0 ]; then
    echo -e "Cache space freed: ${GREEN}$(format_size "$TOTAL_SAVED")${NC}"
fi

if [ -d "$ARCHIVE_DIR" ]; then
    echo -e "Backup files moved to: ${YELLOW}$ARCHIVE_DIR${NC}"
    echo ""
    echo "Review the archived files, and if everything works:"
    echo -e "  ${BLUE}rm -rf $ARCHIVE_DIR${NC}"
fi

echo ""
echo -e "${BLUE}What was preserved:${NC}"
echo "  ✓ Active config files (.zshrc, .zshenv, .gitconfig)"
echo "  ✓ All conda environments"
echo "  ✓ All Homebrew packages"
echo "  ✓ All installed tools"
echo ""
