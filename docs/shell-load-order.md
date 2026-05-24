# Shell load order — what runs when, and why it matters

> The single biggest source of "my dotfiles don't work the way I expected"
> debugging is misunderstanding which file gets sourced when. Zsh has four
> initialization files, each with a specific purpose, and getting them mixed
> up causes the symptoms you're trying to fix to reappear in mystifying ways.

This essay covers the four-file load order, what belongs in each file, and
the layered-dotfile-manager footgun that bites every Home Manager user
exactly once.

The shell load order is one of those things that's perfectly documented
(`man zsh`, sections "STARTUP/SHUTDOWN FILES") and almost never read. Most
people learn it backwards: they put something in the wrong file, see a
symptom, paste a fix from Stack Overflow into yet another wrong file, and
end up with a `.zshrc` that's half configuration and half archaeology.

---

## The short answer (TL;DR)

Zsh sources these four files, in this order, every time you start a shell:

```text
1. ~/.zshenv      [ALL shells — interactive, scripts, subshells, everything]
        ↓
2. ~/.zprofile    [LOGIN shells only — first terminal after boot, SSH session, etc.]
        ↓
3. ~/.zshrc       [INTERACTIVE shells — what you actually use day-to-day]
        ↓
4. ~/.p10k.zsh    [Powerlevel10k theme — sourced FROM .zshrc, not by zsh itself]
```

The shape that almost always works:

| File | Put in here |
|------|-------------|
| `.zshenv` | Environment variables every process needs (`EDITOR`, `LANG`, `PATH` essentials) |
| `.zprofile` | Things that should run once per login session (Homebrew shellenv, Nix daemon source) |
| `.zshrc` | Aliases, functions, prompt config, plugin loading, completion — everything interactive |
| `.p10k.zsh` | Powerlevel10k's generated theme config (treat as opaque; regenerate via `p10k configure`) |

The rest of this essay is *what goes wrong* when you put the right thing in
the wrong file.

---

## What each file is actually for

### `.zshenv` — the universal one

`.zshenv` is the ONLY init file zsh sources for non-interactive shells.
Script you run with `zsh script.sh`? Sources `.zshenv` only. GUI app that
spawns a shell subprocess? Sources `.zshenv` only. Cron job? Sources
`.zshenv` only.

This is the most important and most misused fact about zsh. Things that
need to be visible to ALL of these contexts go here:

- `EDITOR` and `VISUAL` (so `git commit` opens the right editor)
- `LANG` and `LC_*` (locale settings)
- `PATH` essentials that scripts depend on
- API keys and tokens that scripts need (but consider direnv first)

What doesn't go in `.zshenv`:

- Aliases (only interactive shells parse them)
- Functions you call interactively
- Plugin loaders (Oh My Zsh, zinit, etc. — these need an interactive shell)
- Anything slow to evaluate — `.zshenv` runs on every single zsh invocation,
  including ones you don't see (subshells inside scripts, etc.)

A bloated `.zshenv` makes everything that uses `zsh` slower, including
build tools, editors, and IDEs that spawn shells in the background. Keep
it minimal.

### `.zprofile` — the login-shell one

`.zprofile` runs once per **login shell** — the first terminal you open
after boot, or any SSH session. On macOS, every Terminal.app or iTerm2
window starts a login shell by default, so `.zprofile` runs every time
you open a new window. On Linux, login shell vs interactive shell
behavior depends on your terminal emulator's settings; check with:

```bash
echo $- | grep -q i && echo "interactive" || echo "not interactive"
[[ -o login ]] && echo "login shell" || echo "not login"
```

Things that belong here:

- **Homebrew shellenv** — `eval "$(/opt/homebrew/bin/brew shellenv)"`. Sets
  `PATH`, `MANPATH`, and `INFOPATH` so GUI-launched apps can find brew tools.
- **Nix daemon source** — `. /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh`.
  Same reason: Nix needs PATH set up before login completes so GUI apps
  inherit the right environment.
- **Anything that should run once per login session**, not once per
  interactive shell.

A common confusion: people put `export PATH=...` lines in `.zshrc` and
then wonder why GUI apps launched from Spotlight or the Dock can't find
their tools. GUI apps get the `.zprofile`-time environment, not the
`.zshrc`-time one. `.zshrc` runs for terminal windows only; the launchd
environment that spawns apps was set at login.

### `.zshrc` — the interactive workhorse

This is where almost everything you actually configure lives:

- Aliases
- Shell functions
- Plugin loading (Oh My Zsh, custom plugins)
- Completion setup (`compinit`)
- Prompt configuration (including the Powerlevel10k `source ~/.p10k.zsh` line)
- History settings
- Keybindings
- Hook functions (`precmd`, `preexec`)

If you've only ever edited one zsh config file, this is the one.

### `.p10k.zsh` — the generated theme file

If you use Powerlevel10k, running `p10k configure` writes a ~1500-line
`~/.p10k.zsh`. It's auto-generated and most of it is dormant (options for
prompt elements you didn't enable).

Treat `.p10k.zsh` as opaque under most circumstances. Re-run
`p10k configure` to change what's in it; don't hand-edit unless you
know exactly which variable you're hunting.

That said: the file DOES contain a few opinionated choices worth knowing
about. If you ship a trimmed version in a public repo (the way this
repo's [`shell/p10k.zsh`](../shell/p10k.zsh) does), keep the comments
explaining what each non-default block does. A reader running
`p10k configure` themselves will get the raw output and want to know
which custom bits to preserve.

---

## The order inside `.zshrc`

`.zshrc` is one file, but the order of things inside it matters as much
as the order between the four init files. Get the internal order wrong
and tools step on each other.

The order this repo uses, roughly:

```text
1.  Powerlevel10k Instant Prompt          # must be first line — see below
2.  Oh My Zsh + plugins
3.  History configuration
4.  FZF setup
5.  NVM lazy-load wrapper                 # not eager NVM source — see node/
6.  Conda initialization                  # adds conda's paths to $PATH
7.  PATH reconstruction                   # explicitly reorders $PATH
8.  Language toolchains (Cargo, etc.)
9.  Tool integrations (direnv, zoxide)
10. User aliases and functions
11. Completion system (compinit)
12. Source ~/.p10k.zsh
13. Home Manager aliases.sh               # LAST, on purpose — see footgun below
```

The non-obvious ones:

**Step 1 — Powerlevel10k Instant Prompt must be the absolute first line.**
The instant-prompt cache lets your prompt render before the rest of
`.zshrc` finishes loading. Any output before the instant-prompt directive
(an `echo`, a stray `[ -f ... ]&& source ...` that prints something)
breaks the cache and causes a warning. Errors get loud about this.

**Step 7 — PATH reconstruction must come AFTER conda init.** Conda's init
script prepends its own paths to `$PATH`. If you want `~/bin` (or
Homebrew) to take priority over conda's bundled Python, you need to
rewrite `$PATH` explicitly after conda has had its say. The pattern:

```zsh
typeset -U path                # prevent duplicate entries
path=(
  $HOME/bin                    # your scripts first
  $HOME/.cargo/bin             # Rust/Cargo binaries
  /opt/homebrew/bin            # Homebrew formulae
  /opt/homebrew/sbin
  # ... other priorities ...
  $path                        # preserve everything else conda/system added
)
```

`typeset -U path` is zsh's deduplication primitive. Without it,
re-sourcing `.zshrc` (which people do constantly while iterating)
duplicates every `PATH` entry, and `which` starts returning the wrong
binary because the prepended duplicate-of-old-entry wins.

See [`docs/path-management.md`](path-management.md) for the full PATH
discussion.

**Step 13 — Home Manager aliases LAST.** This is the centerpiece of the
next section.

---

## The layered-dotfile-manager footgun

If you use Home Manager (or any other tool that generates a sourced
file like `aliases.sh`), there's a load-order gotcha that bites every
new user exactly once:

```text
Your .zshrc aliases load first
              ↓
Home Manager's aliases.sh sourced LAST
              ↓
Home Manager WINS on every conflict
```

The mechanism: at the bottom of your `.zshrc`, you have a line like:

```zsh
[[ -f "$HOME/.config/home-manager/aliases.sh" ]] && \
    source "$HOME/.config/home-manager/aliases.sh"
```

That file is regenerated every time you run `home-manager switch`. It
contains all the aliases defined in `home.nix`. Because it sources LAST
in your `.zshrc`, anything you defined earlier in the same file gets
silently overridden.

### What this looks like in practice

You spent an evening hand-tuning `alias ll='eza -lah --git'` in
`.zshrc`. Two weeks later you decide `ll` should also include
`--group-directories-first`. You edit `.zshrc`, save, restart the
shell. `ll` still doesn't include `--group-directories-first`.

You re-edit. Restart. Same thing.

You add an `echo "loading my .zshrc ll line"` next to the alias.
The echo prints. The alias still doesn't take. You start questioning
your understanding of shell scripting.

The cause: `home.nix` has its own `programs.zsh.shellAliases.ll = "eza
-lah --git"` line, generating an `aliases.sh` that defines `ll`
without `--group-directories-first`. That file sources after your
`.zshrc` alias, overwriting it. The `echo` runs at `.zshrc`-time and
the alias IS defined at `.zshrc`-time — but a moment later, the
Home Manager source line redefines it.

### Why this design exists (and why fighting it is a mistake)

It's tempting to "fix" this by sourcing Home Manager's `aliases.sh`
*first* in `.zshrc`, so your hand-tuned aliases win. Don't.

Home Manager is a **cross-platform declarative system**. The whole
point of putting an alias in `home.nix` is that you get the same
alias on every machine where you apply that config — your Mac, your
Linux workstation, the VM you SSH into. If you let `.zshrc` override
Home Manager, you're saying "this machine is special and shouldn't
match my declarative config." That's exactly the situation Home
Manager exists to prevent.

The right move when you notice a conflict:

1. **Decide where the alias should live.** Cross-platform thing you
   want everywhere? Move it to `home.nix`, run `home-manager switch`,
   delete it from `.zshrc`. Mac-specific or experimental? Keep it in
   `.zshrc` and remove it from `home.nix`.

2. **Don't define the same thing in both files.** Pick one source of
   truth per alias. Overlaps without a reason are just confusion
   waiting to ambush you in three months.

3. **If you genuinely want machine-specific overrides**, source a
   `~/.zshrc.local` AFTER the Home Manager source line. Same mechanism
   that made Home Manager win; flip it to make `~/.zshrc.local` win.
   But this is a workflow choice, not a fix.

### The general principle

**The file that sources last wins.** This isn't a Home Manager quirk
— it's how every shell init system works. Bash's `.bashrc` does the
same thing if you source a second file from the bottom of it. The
"layered" pattern is intentional, but understanding which layer wins
where is on you.

When you adopt a new dotfile manager (Home Manager, chezmoi, GNU
Stow, YADM with hooks, anything), the very first thing to verify is
**where in your shell init the manager's generated content gets
sourced**. If the answer is "last," then that manager wins on
conflicts. If "first," then your hand edits win. Neither is wrong;
just know which you've chosen.

---

## Where common things actually belong

A quick reference for the moves people get wrong:

| You want to... | Put it in... | Not in... |
|---------------|--------------|-----------|
| Set `EDITOR=nvim` | `.zshenv` | `.zshrc` (GUI apps won't see it) |
| Add `~/bin` to `$PATH` for everything | `.zshenv` | `.zshrc` (scripts won't see it) |
| Add a Homebrew tool to `$PATH` for GUI apps | `.zprofile` | `.zshrc` |
| Define `alias ll='eza -lah'` | `.zshrc` | `.zshenv` (aliases aren't read there) |
| Configure your prompt | `.zshrc` (or `.p10k.zsh` via `.zshrc`) | `.zprofile` |
| Source Oh My Zsh | `.zshrc` | anywhere else |
| Run `conda init` output | `.zshrc` | anywhere else |
| Initialize NVM | `.zshrc` (lazy-loaded) | `.zshenv` (slow + breaks scripts) |
| Set an API key for a specific project | `.envrc` via direnv | any global init file |
| Add a personal script directory to `$PATH` | `.zshenv` | `.zshrc` |

The pattern: things every process needs go in `.zshenv`. Things logins
need go in `.zprofile`. Things only interactive shells use go in
`.zshrc`.

---

## Debugging the load order

When something's not working as you expect, the fastest diagnostic is
to figure out where the offending line is actually being set. A few
techniques:

```bash
# Where is this alias defined?
type ll
# → ll is an alias for eza -lah --git
# (tells you what it is, but not which file defined it — combine with
# the next command)

# Trace every file zsh sources during startup
zsh -xvi 2>&1 | grep -E "ll=|alias ll"
# (verbose mode; noisy but shows the path to each source line)

# Check which environment variables come from where
zsh -c 'echo $PATH'
# vs
bash -c 'zsh -c "echo $PATH"'
# (different parents → different inherited env → spot the difference)

# Confirm which init files exist and were touched recently
ls -la ~/.zshenv ~/.zprofile ~/.zshrc ~/.p10k.zsh
```

For the specific Home Manager case:

```bash
# What aliases does Home Manager think it's writing?
cat ~/.config/home-manager/aliases.sh | head -20

# What did you write in home.nix?
grep -A 20 "shellAliases" ~/.config/home-manager/home.nix

# Was the file regenerated recently? (after your latest switch?)
stat ~/.config/home-manager/aliases.sh
```

If `aliases.sh` is older than `home.nix`, you forgot to run
`home-manager switch` after editing. Common cause of "my new alias
isn't loading" that has nothing to do with the load order itself.

---

## What's not in this essay

- **Bash's `.bashrc` / `.bash_profile` / `.profile` split** — same shape,
  different filenames. Most of this essay translates if you swap zsh
  terminology for bash.
- **Fish shell's `config.fish`** — Fish doesn't have the multi-file
  layering. One config file, no load-order subtlety.
- **`/etc/zshenv`, `/etc/zprofile`, `/etc/zshrc`** — system-wide
  equivalents that run before the user files. macOS uses
  `/etc/zprofile` to call `path_helper` which builds `$PATH` from
  `/etc/paths` and `/etc/paths.d/*`. Worth knowing about if you're
  debugging "where did this `$PATH` entry come from"; usually you
  don't need to touch them.
- **The full Powerlevel10k configuration vocabulary** — that's a
  separate document. See [`shell/p10k.zsh`](../shell/p10k.zsh) in
  this repo for an annotated trimmed version.

---

## Cross-references

- [`shell/`](../shell/) — the actual `.zshrc`, `.zshenv`, `.zprofile`,
  `.p10k.zsh` files this repo ships
- [`nix/`](../nix/) — Home Manager setup, including the load-order
  footgun this essay covers
- [`docs/installation-order.md`](installation-order.md) — install
  order on a fresh machine, complementary to this essay's shell-init
  order
- [`docs/path-management.md`](path-management.md) — deep dive on
  `$PATH` construction (the Step 7 PATH reconstruction in this essay)

---

**Closing thought:** Shell init files reward people who read `man zsh`
once and treat the four-file structure as load-bearing rather than
arbitrary. Almost every "my dotfiles are weird" complaint resolves to
"this thing is in the wrong file, or it's in the right file but
something later is overriding it." The diagnostic tools above will tell
you which of the two it is in under a minute. The fix is usually moving
one line — but knowing which line and where is the entire skill.
