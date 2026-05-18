# ============================================================================
# macos-aliases.zsh - macOS-only aliases
# ============================================================================
# Sourced from .zshrc only when $OSTYPE matches "darwin*". Keeps the main
# .zshrc cross-platform — Linux users see no errors, no broken aliases.
#
# The pattern (in .zshrc):
#   [[ "$OSTYPE" == "darwin"* ]] && [[ -f ~/.config/shell/macos-aliases.zsh ]] \
#       && source ~/.config/shell/macos-aliases.zsh
#
# Add a parallel linux-aliases.zsh if you need one. Don't shove OS-specific
# stuff into the main zshrc with `if [[ "$OSTYPE" ]]` blocks — it gets messy
# fast.
# ============================================================================

# ============================================================================
# Finder visibility toggles
# ============================================================================
# macOS hides dotfiles in Finder by default. These aliases flip the visibility
# and restart Finder so the change takes effect immediately.
#
# Modern alternative: Cmd+Shift+. in any Finder window toggles hidden files
# without restarting Finder. The aliases predate that keyboard shortcut but
# are still useful when you want the change to persist across Finder relaunches.
alias showhidden='defaults write com.apple.finder AppleShowAllFiles YES && killall Finder'
alias hidehidden='defaults write com.apple.finder AppleShowAllFiles NO && killall Finder'

# ============================================================================
# Network helpers
# ============================================================================
# Show the IP address of your local Wi-Fi/Ethernet interface (`en0` on most
# Macs is Wi-Fi; `en1` is sometimes the wired Ethernet on Thunderbolt docks).
# If you don't get output, your interface may be named differently — check
# with `ifconfig | grep -E "^en"` to see all active interfaces.
alias localip='ipconfig getifaddr en0'

# Flush the macOS DNS resolver cache. Useful when:
#   - You just changed /etc/hosts and the change isn't taking effect
#   - You just changed DNS servers and want immediate cutover
#   - A domain is resolving to a stale IP (common after corporate VPN flips)
#
# Requires sudo. Both commands are needed because macOS has TWO DNS caches:
# `dscacheutil` handles the libinfo cache, `mDNSResponder` handles the
# Bonjour/multicast DNS cache. Flushing only one leaves stale entries.
alias flushdns='sudo dscacheutil -flushcache && sudo killall -HUP mDNSResponder'
