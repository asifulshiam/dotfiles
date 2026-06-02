# docs/

The *why* behind the configs. The rest of this repo shows what the setup is; these four essays explain the decisions — the ordering rules and trade-offs that aren't obvious from reading dotfiles alone.

Read them in roughly this order:

- **[installation-order.md](installation-order.md)** — why tooling goes on in a specific sequence (system → package managers → shells → languages), and what breaks when you don't.
- **[shell-load-order.md](shell-load-order.md)** — how `.zshenv` → `.zprofile` → `.zshrc` → `.p10k.zsh` actually load, and the one that trips everyone up: why Home Manager aliases load *last* and win conflicts.
- **[path-management.md](path-management.md)** — keeping `$PATH` sane across Homebrew, Nix, conda, and language version managers without silent hijacks.
- **[package-manager-decision.md](package-manager-decision.md)** — when to reach for Homebrew vs Nix vs conda vs an official installer, instead of defaulting to whatever's habit.

If you only read one, make it **shell-load-order.md** — it's the one with the footgun.
