# PATH management — the search order that decides which binary wins

> Most "wrong version of Python" bugs aren't missing-binary bugs. They're
> ordering bugs. Two copies of `python3` exist on the machine, and the
> wrong one is earlier in `$PATH`. The fix is almost never installing
> something; it's reordering what's already there.

This essay covers what `$PATH` actually is, the four places its entries
come from on a modern Unix-like system, the correct ordering for a
developer machine, and the diagnostic toolkit for "where is this binary
coming from" when something goes wrong.

`$PATH` is one of the oldest pieces of Unix and one of the least
understood. The model is simple — a colon-separated list of directories
searched left to right, first match wins — but the *sources* that
contribute to that list have grown over the decades. On a modern macOS
or Linux machine, four different mechanisms can prepend or append to
`$PATH`, and they don't all run at the same time. Getting them in the
right order is the whole game.

---

## The short answer (TL;DR)

`$PATH` on a developer machine comes from four sources, in roughly this
order during a login:

```text
1. /etc/paths and /etc/paths.d/*     [system — via path_helper at login]
        ↓
2. ~/.zshenv  /  ~/.zprofile         [shell init — your explicit construction]
        ↓
3. ~/.zshrc                          [interactive shell — your explicit construction]
        ↓
4. Activation hooks                  [conda activate, nvm use, etc. — at function-call time]
```

The shape that almost always works on a developer machine:

| Position | What goes here | Why |
|----------|----------------|-----|
| 1 | `~/bin` (or `~/.local/bin`) | Your own scripts override everything |
| 2–3 | Language-tool overrides (`~/.cargo/bin`, Mason tools) | Tools you manage yourself, by name |
| 4–5 | Homebrew (`/opt/homebrew/bin`, `/opt/homebrew/sbin`) | Modern CLI tools preferred over system |
| 6–7 | Nix profile (`~/.nix-profile/bin`, `/nix/var/nix/profiles/default/bin`) | Declarative tools, lower than Homebrew |
| 8–11 | Language managers (Conda, NVM dirs, `$JAVA_HOME/bin`, etc.) | After the binary you trust most |
| 12–16 | System (`/usr/local/bin`, `/usr/bin`, `/bin`, `/usr/sbin`, `/sbin`) | Fallback only |
| trailing | Vendor-installer paths via `/etc/paths.d/*` | Low priority is fine |

The principle in one line: **operator scripts first, modern tools second,
language managers third, system last, vendor injections at the end.**

The rest of this essay is *why* this order, what the four sources
actually do, and which footguns each one is responsible for.

---

## The four sources, in detail

### 1. `path_helper` and `/etc/paths.d/`

On macOS, the first thing that builds `$PATH` for a login shell is
`/etc/zprofile`, which calls a small binary called `path_helper`. That
binary reads two things:

- `/etc/paths` — a flat file listing the base system directories
  (`/usr/local/bin`, `/usr/bin`, `/bin`, `/usr/sbin`, `/sbin`)
- `/etc/paths.d/*` — a directory where third-party installers drop
  files, one per package, listing additional directories

Anything in `/etc/paths.d/*` gets appended to `$PATH` at login. The user
never edits these files directly — they appear when you run a vendor
`.pkg` installer that wants its CLI tools on your shell's path.

On a clean macOS install, `/etc/paths.d/` is empty or nearly so. After
installing a few vendor toolchains (say, VMware, an iTerm helper, an
STM32 toolchain, an LM Studio CLI), it might look like:

```bash
$ ls /etc/paths.d/
40-XQuartz   MacGPG2      Wireshark
```

The exact entries depend on what you've installed. `40-XQuartz`
appears for anyone with the X11 server; other names show up after
running vendor `.pkg` installers. Each file is named after the
vendor's package and contains a single line: the path to add.

**This is the silent-injection vector.** A `.pkg` installer drops a
file here, and on your next login a new directory is on your `$PATH`
without anything in your `~/.zshrc` explaining where it came from. The
trace evidence is in `/etc/paths.d/`, not in your dotfiles.

Linux has the same pattern via `/etc/profile.d/*.sh` — shell snippets
sourced at login that often modify `$PATH`. The mechanism differs (full
scripts versus path-only files) but the principle is identical:
system-wide additions happen before your user config gets a vote.

**Auditing what's there:**

```bash
# macOS — list the files and their contents
ls /etc/paths.d/ && echo "---" && cat /etc/paths.d/*

# Linux — list the scripts (read them individually; they're shell code)
ls /etc/profile.d/
```

**What to do about it:** mostly, leave them alone. Vendor injections
land at the *end* of `$PATH` by default, which means they don't shadow
anything important. Trying to remove them by editing `/etc/paths.d/`
fights the system; the right move is to ensure your own shell init
constructs `$PATH` in a way that puts your priorities first, and lets
the vendor entries trail.

### 2. `~/.zshenv` and `~/.zprofile`

These are the per-user shell init files that can modify `$PATH` before
the interactive shell starts. See [`docs/shell-load-order.md`](shell-load-order.md)
for the full four-file load order; the short version is:

- `.zshenv` runs for *every* zsh invocation including scripts and
  subshells. PATH essentials that scripts need go here.
- `.zprofile` runs for *login shells* only. Things like Homebrew's
  `shellenv` invocation (which appends `/opt/homebrew/bin` to `$PATH`)
  belong here so they only run once per login session.

The convention this repo follows:

```bash
# ~/.zprofile (login shells)
eval "$(/opt/homebrew/bin/brew shellenv)"
```

That single line tells Homebrew to add itself to `$PATH`, set
`$HOMEBREW_PREFIX`, and a few related variables. It runs once at login;
the result is inherited by every interactive shell you open after.

### 3. `~/.zshrc`

The interactive shell is where you construct `$PATH` deliberately. This
is where the order in the TL;DR table actually gets enforced. The
pattern this repo uses:

```bash
# Late in ~/.zshrc, AFTER conda init and any other tool initialization
typeset -U path  # Prevent duplicates (zsh-specific)

path=(
  $HOME/bin
  $HOME/.local/share/nvim/mason/bin
  $HOME/.cargo/bin
  /opt/homebrew/bin
  /opt/homebrew/sbin
  $HOME/.nix-profile/bin
  /nix/var/nix/profiles/default/bin
  $HOME/miniconda3/bin
  $HOME/miniconda3/condabin
  /usr/local/bin
  /usr/bin
  /bin
  /usr/sbin
  /sbin
  $path  # Preserve anything path_helper or earlier init added
)
```

Two things are worth highlighting:

**`typeset -U path`** is the zsh-specific declaration that makes the
`path` array unique. Without it, re-sourcing `.zshrc` or opening a
subshell can double entries — `$PATH` grows to 60+ entries and you
spend an afternoon wondering why everything is slow. With `typeset -U`
in place, duplicates are silently dropped on insert.

**The trailing `$path`** preserves whatever was already there from
`path_helper` and earlier init files. Without it, every vendor entry
in `/etc/paths.d/` would be lost; you'd have to know about each one
and re-add it manually. The trailing `$path` lets those entries stay
in their natural low-priority position.

### 4. Activation hooks (conda, NVM, virtualenvs)

The fourth source isn't a file at all — it's tools that modify `$PATH`
on demand, after the shell is already up. The two main offenders on a
developer machine:

**Conda's `conda activate` prepends the env's bin directory.** Run
`conda activate ml`, and `~/miniconda3/envs/ml/bin` jumps to the front
of `$PATH`. Run `conda deactivate`, and it's removed. This is how
`python` and `pip` swap between envs without any path-rewriting magic
visible to you.

**NVM's lazy-load function prepends the active Node version's bin.**
The repo's `node/` section ships a lazy-load pattern: NVM defines a
shell function called `nvm` (and shims for `node` / `npm`) that loads
the actual NVM script only on first call. The result: in a fresh shell
you see `~/bin` at position 1; after the first time you run `node`,
`~/.nvm/versions/node/<version>/bin` is at position 1 and `~/bin` is
at position 2.

**This is normal**, but it confuses people every time. The fix is
*not* to disable NVM — it's to know that "fresh shell" and "shell that
has called node already" are two different PATH states, and to verify
PATH order in a fresh shell when you care about the baseline.

```bash
# In a brand-new terminal (no node/npm/nvm called yet):
echo $PATH | tr ':' '\n' | head -3
# /Users/you/bin
# /Users/you/.local/share/nvim/mason/bin
# /opt/homebrew/bin

# After calling 'node --version':
echo $PATH | tr ':' '\n' | head -3
# /Users/you/.nvm/versions/node/v22.x.x/bin
# /Users/you/bin
# /Users/you/.local/share/nvim/mason/bin
```

Both are correct. The second one is what you get from running a script
that calls `node` early; the first is what `~/.zshrc` actually
constructs. Diagnostics that compare PATH against a documented
baseline must use a fresh shell.

---

## Why this order, not some other order

The principle is **highest-trust paths first, lowest-trust paths last**.
"Trust" here means *how confident you are that the binary at that
location is the one you want to run when you type its name*.

- `~/bin` first — your own scripts. If you wrote `~/bin/deploy`, you
  want `deploy` to mean *your* deploy script, not some package that
  happens to install a binary by the same name.
- Modern CLI tools (Homebrew, Cargo) before system. The system `find`,
  `grep`, and `sed` on macOS are ancient BSD versions; Homebrew ships
  GNU versions that match Linux behavior. Putting Homebrew first means
  scripts behave the same way on both platforms.
- Language managers (Conda, NVM, `$JAVA_HOME`) after the binary you
  trust most. This is the subtle one. Conda's init script prepends to
  `$PATH` if you let it. If conda runs after your explicit path
  construction, conda wins — `python3` becomes conda's python, which
  is probably not what you want for system scripts. The fix is to
  construct `$PATH` *after* conda init in `.zshrc`, so your order
  overrides conda's.
- System paths (`/usr/bin`, `/bin`) as fallback. They have to be on
  `$PATH` somewhere — every standard Unix utility lives there — but
  they're the last resort, not the first reach.
- Vendor injections (`/etc/paths.d/*`) trailing. Vendor tools chose
  to install themselves; they don't get to shadow your daily drivers.

The order is *opinionated*. A different developer might put Cargo
ahead of Homebrew, or skip Mason entirely, or put `$JAVA_HOME/bin`
earlier. The principle (operator first, system last) is what matters;
the exact ordering within each tier is taste.

---

## Footguns

### 1. The `/etc/paths.d/` silent injection

Installing a vendor `.pkg` adds an entry to `/etc/paths.d/`, which
appends to `$PATH` on next login. Nothing in your shell config
explains where the new entry came from. If you don't know to look in
`/etc/paths.d/`, you'll spend half an hour trying to find the
shell-init line that added it.

**Symptom:** A new directory appears in `echo $PATH` after you install
a tool, but `grep -r <directory> ~/.z*` finds nothing.

**Diagnostic:**

```bash
ls /etc/paths.d/
cat /etc/paths.d/*
```

**Fix:** Usually none required — vendor entries land at the end of
`$PATH` and don't shadow anything. Document them in your system notes
so they're not mysterious on the next audit.

### 2. `typeset -U path` missing → duplicate explosion

Without `typeset -U path` (or its bash equivalent of manual deduping),
re-sourcing `.zshrc` or any code path that re-runs your PATH
construction doubles the array. Three resourcings → `$PATH` has 3× the
entries. Every `command -v` lookup gets slower; some tools that scan
`$PATH` start choking.

**Symptom:** Shell feels slow. `echo $PATH | tr ':' '\n' | wc -l`
shows 60+ entries on what should be a ~30-entry machine.

**Diagnostic:**

```bash
echo $PATH | tr ':' '\n' | sort | uniq -c | sort -rn | head
# Any entry with count > 1 is a duplicate.
```

**Fix:** Add `typeset -U path` *before* the `path=( ... )`
construction in `.zshrc`. The declaration must come first; if it runs
after, the existing duplicates aren't cleaned up retroactively. Open
a fresh shell to confirm.

### 3. NVM (and similar) prepending on first call

The NVM lazy-load pattern means `$PATH` looks different before and
after the first `node` invocation. If you do `which node` early to
verify setup and it shows the Homebrew node, then NVM hasn't loaded
yet — `which node` triggers the lazy-load and *future* `which node`
calls show the NVM version.

**Symptom:** `which node` shows different answers depending on what
you've done in the shell so far.

**Diagnostic:**

```bash
# In a fresh shell, before any node call:
type -a node
# node is a shell function from your NVM lazy-load
# node is /opt/homebrew/bin/node    [if Homebrew node also installed]

# After calling node:
type -a node
# node is /Users/you/.nvm/versions/node/v22.x.x/bin/node
# node is /opt/homebrew/bin/node
```

The function-then-binary transition is the lazy-load doing its job,
not a bug. If you want the function to load eagerly (say, for a script
that needs `nvm use` to work in non-interactive mode), source it
directly:

```bash
source "$(brew --prefix nvm)/nvm.sh"
nvm use --silent default
```

But this defeats the startup-time win that motivates the lazy load in
the first place. Usually the lazy load is the right call and the
"weird PATH" is just a thing to be aware of.

### 4. Sourcing `.zshrc` mid-session reorders `$PATH`

If you edit `.zshrc` and run `source ~/.zshrc` instead of opening a
fresh terminal, the PATH construction re-runs. Anything that prepended
to `$PATH` between the original shell start and your `source` call
(conda activate, NVM lazy-load) gets potentially re-shuffled or
de-duplicated against the freshly-rebuilt `path=( ... )` array.

**Symptom:** A tool that was on `$PATH` (because you activated its
env, or called `node` to trigger NVM) vanishes after `source ~/.zshrc`.

**Diagnostic:** Compare `$PATH` before and after the `source`.

**Fix:** Either re-activate the env / re-trigger the lazy-load after
sourcing, or — better — open a fresh terminal. `source ~/.zshrc` is
useful for testing changes but not equivalent to a fresh shell.

### 5. PATH set in `.zshenv` instead of `.zshrc`

`.zshenv` runs for non-interactive shells too — every `zsh script.sh`,
every `git hooks` that shells out, every IDE subshell. If you put a
slow or heavy PATH construction in `.zshenv`, you pay that cost on
every script invocation. Worse, if the construction depends on a tool
not present in some contexts (Homebrew on a CI runner, conda in a
container), `.zshenv` will spam errors into every subshell.

**Symptom:** Scripts feel slow, or stderr fills with "command not
found" noise from shell init that nobody intended to see.

**Fix:** Keep `.zshenv` minimal — only environment variables every
context needs (`EDITOR`, `LANG`). Build the full PATH in `.zshrc`,
which is interactive-only and doesn't run for scripts. The detailed
load-order explanation is in [`docs/shell-load-order.md`](shell-load-order.md).

---

## The diagnostic toolkit

A small kit of commands handles 90% of "where is this binary coming
from" questions:

### `echo $PATH | tr ':' '\n' | nl`

Numbered PATH, one entry per line. Fastest way to see the order.

```bash
$ echo $PATH | tr ':' '\n' | nl
     1  /Users/you/bin
     2  /Users/you/.local/share/nvim/mason/bin
     3  /Users/you/.cargo/bin
     4  /opt/homebrew/bin
     5  /opt/homebrew/sbin
     ...
```

### `which -a <command>`

Show *all* directories where `<command>` exists on `$PATH`, in order.
The default `which` shows only the first match (the winner); `-a`
shows everyone in the running.

```bash
$ which -a python3
/Users/you/miniconda3/bin/python3
/opt/homebrew/bin/python3
/usr/bin/python3
```

The first line wins. The second and third lines exist on the system
but are shadowed.

### `type -a <command>`

Like `which -a`, but also reports shell functions, aliases, and
builtins. Crucial when a command name has been intercepted.

```bash
$ type -a node
node is a shell function from /opt/homebrew/opt/nvm/nvm.sh
node is /opt/homebrew/bin/node
```

That output tells you that `node` is a function (the NVM lazy-load
shim) *before* it's the Homebrew binary. The function loads NVM on
first call. If you want the Homebrew binary directly, you'd have to
call it by absolute path or remove the shim.

### `command -v <command>`

POSIX-compliant minimal lookup. Returns 0 if the command exists and
prints its first-match path; returns non-zero silently if not. The
right primitive for scripts:

```bash
if command -v rg >/dev/null 2>&1; then
  rg "$pattern" .
else
  grep -r "$pattern" .
fi
```

### `whichpy` (or equivalent) for the conda/system-python case

The recurring "which python is active" question deserves its own
function because the answer depends on whether a conda env is active.
The repo's `shell/zshrc` includes a `whichpy` function (see
[`shell/zshrc`](../shell/zshrc)) that reports:

- Active conda env (or `(none)` for base/system)
- `which python3` and `which python` outputs
- Each binary's version

A one-line version, in case you want it ad-hoc:

```bash
echo "${CONDA_DEFAULT_ENV:-(none)}: $(which python3) -> $(python3 --version 2>&1)"
```

### Verifying PATH count against a documented baseline

If you maintain a baseline (say, "fresh shell, 28 entries"), the
verification is:

```bash
# Open a brand-new terminal. Do NOT run node/npm/nvm before this.
echo $PATH | tr ':' '\n' | wc -l
```

Any deviation from baseline is a state change worth investigating. The
most common drift sources: a vendor `.pkg` installer dropped a new
file in `/etc/paths.d/`, or you edited `.zshrc` and added/removed a
line.

---

## Linux notes

Most of this essay applies unchanged on Linux. The differences:

- **`/etc/profile` and `/etc/profile.d/*.sh`** replace macOS's
  `/etc/zprofile` + `path_helper` + `/etc/paths.d/`. Same purpose,
  different mechanism: profile.d scripts are full shell snippets, so
  they can do more than just append paths.
- **No `path_helper` binary.** The job is done directly by shell
  scripts in `/etc/profile.d/`.
- **`/usr/local/bin` ordering varies by distro.** Some distros put it
  before `/usr/bin`, some after. The fix on the user side is the same
  as macOS: construct `$PATH` explicitly in your shell init and don't
  rely on the system default order.
- **Snap and Flatpak inject their own paths.** Snap adds
  `/snap/bin` to `$PATH` via `/etc/profile.d/`. Flatpak runs apps in
  sandboxes that don't affect your shell's `$PATH` at all.

The TL;DR table at the top of this essay translates directly — swap
`/opt/homebrew/bin` for wherever your distro puts the dev-tool paths
(usually `/usr/local/bin` or a Linuxbrew prefix like
`/home/linuxbrew/.linuxbrew/bin`), and the principle stays the same.

---

## What's not in this essay

- **Windows `PATH`** — different model entirely (registry-stored
  system + user PATHs, semicolon-separated, case-insensitive). The
  zsh/bash conventions in this essay don't translate. WSL2 users have
  a normal Linux `$PATH` inside the WSL distro plus a translation
  layer that exposes Windows binaries; the Linux side of that follows
  this essay.
- **Fish shell's `fish_user_paths`** — Fish manages `$PATH` via a
  universal variable instead of shell-init construction. The
  equivalent of `typeset -U path` is built in.
- **`launchd` PATH for GUI apps on macOS** — apps launched from
  Dock or Spotlight inherit `launchd`'s `$PATH`, which is set by
  `launchctl config user path` and isn't affected by your shell init.
  Relevant if you wonder why a GUI editor can't find a CLI tool that
  works fine in Terminal. Search "launchd PATH" or "launchctl config
  path" for the fix.
- **Per-process `PATH` overrides** — `PATH=/custom/path some-command`
  works for one-off invocations without changing your shell's `$PATH`.
  Useful for testing, not a strategy for permanent config.

---

## Cross-references

- [`shell/`](../shell/) — the `.zshrc` and `.zshenv` files this repo
  ships, including the PATH construction this essay describes
- [`node/`](../node/) — NVM lazy-load pattern that produces the
  "fresh shell vs after-first-node-call" PATH difference
- [`python/`](../python/) — conda discipline that depends on PATH
  order to avoid hijacking `python3`
- [`docs/shell-load-order.md`](shell-load-order.md) — the four-file
  init order; this essay is the PATH-construction step within it
- [`docs/installation-order.md`](installation-order.md) — install
  order on a fresh machine, which produces the PATH layout this
  essay assumes

---

**Closing thought:** `$PATH` is the most-touched and least-understood
configuration on a Unix machine. Most developers go years without
reading what `path_helper` does or noticing that `/etc/paths.d/`
exists, then hit one mysterious "wrong version" bug and discover all
of it at once. The diagnostic toolkit above — `which -a`, `type -a`,
the numbered PATH dump — turns those bugs from afternoons of
debugging into 30-second checks. The fix is almost never installing
something new; it's reordering what's already there, in the file
where ordering is actually constructed.
