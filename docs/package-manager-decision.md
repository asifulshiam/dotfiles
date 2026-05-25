# Package manager decision — which manager, for which layer

> The "which package manager should I use?" question is almost always
> asked as a competition: Homebrew vs Conda vs Nix, pick a winner. It's
> the wrong frame. The managers don't compete. They occupy different
> layers of your machine, and the right answer is to use each one for
> the layer it's built for.

This essay covers the four package managers this repo treats as
first-class on a developer machine — Homebrew, Conda, Nix (via Home
Manager), and pip — what each one is *for*, and the layering principle
that decides which gets used when.

The framing matters. A developer who treats the managers as alternatives
to each other ends up with three half-installed ecosystems, a `pip
install` polluting system Python, and a `~/.zshrc` that's trying to
reconcile state from all of them. A developer who treats them as layers
ends up with each tool installed exactly once, in the manager built for
its job, with no overlap.

---

## The short answer (TL;DR)

The four managers, by layer:

```text
┌─────────────────────────────────────────────────────────────────┐
│  Layer 4: Project-isolated Python      → Conda                  │
│           (ML envs, data work, anything with pinned deps)       │
├─────────────────────────────────────────────────────────────────┤
│  Layer 3: Declarative dotfile config   → Nix + Home Manager     │
│           (cross-platform aliases, env vars, program configs)   │
├─────────────────────────────────────────────────────────────────┤
│  Layer 2: OS-level CLI tools and apps  → Homebrew               │
│           (ripgrep, bat, git, GUI apps via Cask)                │
├─────────────────────────────────────────────────────────────────┤
│  Layer 1: System base                  → Apple CLT / apt / dnf  │
│           (clang, make, libc — provided by the OS)              │
└─────────────────────────────────────────────────────────────────┘

  ⊘ pip install (globally)  → AVOID. Use Conda or pipx for isolation.
```

The shape that almost always works:

| You want to install... | Use | Why |
|------------------------|-----|-----|
| A CLI tool (ripgrep, bat, fd) | Homebrew | It's in the brew formula index, gets versioned updates, single command |
| A GUI app (VS Code, Obsidian) | Homebrew Cask | Same maintenance story as CLI brew formulae |
| A Python library (numpy, pandas, torch) | Conda (inside a project env) | Solves binary deps, isolates per-project, doesn't pollute system Python |
| A shell alias or env var across machines | Nix + Home Manager | Declarative, one config syncs to every Mac and Linux machine |
| A Node version | NVM | Per-shell version switching; install NVM itself via Homebrew |
| A Rust toolchain | rustup | Rust's official multiplexer; install via official script, not Homebrew |
| A vendor-specific GUI not in Homebrew | The vendor's `.dmg` / `.pkg` | Honest fallback when no manager carries it |

The principle in one line: **system at the bottom, OS tools above,
declarative config above that, project-isolated runtimes on top.** Each
manager owns its layer; no manager tries to do another manager's job.

The rest of this essay is *why* this layering, what each manager is
actually for, and the footguns at the boundaries between layers.

---

## The layering principle

The four managers in the TL;DR look like alternatives because they all
install software. They aren't. They differ on three axes that decide
which one is right for a given job:

**Scope.** Homebrew installs *system-wide* — a brew-installed `ripgrep`
is on `$PATH` for every shell, every project, every user on the
machine. Conda installs *per-environment* — a conda-installed `numpy`
only exists when you've activated the env that contains it. Nix
installs *per-user, declaratively* — Home Manager rewrites your
`~/.config/` on every `home-manager switch`, and the result is whatever
the `home.nix` file says it should be.

**Reproducibility.** A Brewfile snapshots which formulae are installed,
but not their exact versions — `brew bundle restore` on a new machine
installs the latest version of each formula listed, not the version you
had. A conda `environment.yml` (especially with `--from-history`)
pins enough to reproduce the env on another machine with the same
architecture. A Nix `home.nix` pins to the nixpkgs commit, so the same
config on the same nixpkgs revision produces byte-identical software.

**Lifecycle.** Homebrew tools stick around until you `brew uninstall`
them. Conda envs are created and destroyed routinely — one per project,
torn down when the project ends. Nix's Home Manager keeps generations
of every config, and `home-manager switch` lets you roll back to a
prior state if today's edit breaks something.

These three axes — scope, reproducibility, lifecycle — are why the
managers don't compete. Each axis points at a different layer of the
machine. Homebrew is the OS-tools layer: system-wide scope, loose
reproducibility, persistent lifecycle. Conda is the project-runtime
layer: per-env scope, tight reproducibility, transient lifecycle. Nix
is the declarative-config layer: per-user scope, exact reproducibility,
generational lifecycle.

Once the layers are named, the "which one?" question collapses. You
don't pick a *manager*; you pick a *layer*, and the manager follows.

---

## Each manager, in depth

### Homebrew — the OS-tools layer

Use Homebrew for anything that wants to be globally available on the
machine: CLI tools (`ripgrep`, `bat`, `fd`, `fzf`), language toolchains
that have well-maintained formulae (`git`, `node` if you don't use NVM,
`postgresql@15`), and GUI apps via `--cask` (VS Code, Obsidian, Docker
Desktop).

**Why Homebrew and not the system package manager?** On macOS, there
isn't one. Apple's CLT covers the C compiler and a few utilities;
everything else is BYO. On Linux, `apt`/`dnf`/`pacman` exist, but
distros ship older versions of CLI tools — Ubuntu 24.04's `ripgrep`
trails the latest by a year or more. Homebrew on Linux (Linuxbrew) is
an option for getting the same modern versions cross-platform; the
[`packages/`](../packages/) section covers when to reach for it versus
the native distro manager.

**What Homebrew is bad at:**

- **Python libraries.** A `brew install numpy` exists, but it installs
  numpy into Homebrew's Python — which is *system-wide*, conflicts
  with conda, and forces every project on the machine to share the
  same library version. Don't.
- **Pinned reproducibility.** A Brewfile records names, not versions.
  Restoring a Brewfile on a new machine gives you the latest of each
  formula. Fine for daily-driver tools; not fine for "I need this exact
  pytorch version to reproduce my colleague's training run."
- **Vendor-specific GUI tools that lag.** Some casks trail the
  upstream release by weeks or months. When the vendor's own installer
  is canonical and Homebrew lags, the vendor wins (see "The escape
  hatch" below).

The [`packages/`](../packages/) section ships a curated `Brewfile.macos`
(37 formulae across 8 categories, plus a handful of casks) as an
example of what belongs in the OS-tools layer.

### Conda — the project-isolated Python layer

Use Conda for any Python work where the dependencies matter — which is
essentially all of it once you're past `pip install requests`. ML
projects (`torch`, `tensorflow`, `transformers`), data work (`numpy`,
`pandas`, `scipy`), anything that pins versions, anything that needs
to be reproducible.

**The model:** every project gets its own conda env. The env contains
its own Python, its own libraries, and an activation hook that prepends
the env's `bin/` to `$PATH`. Activating an env doesn't modify any
file outside the env's own directory; deactivating it removes the env's
`bin/` from `$PATH` and leaves no trace. Envs are *cheap* — create
one per project, destroy it when the project ends.

**Why Conda and not pip + venv?** Two reasons:

- **Binary dependencies.** Libraries like `numpy`, `scipy`, `pytorch`,
  and `tensorflow` ship pre-built binaries that need to match the
  machine's architecture, CUDA version, and BLAS implementation. Conda
  solves this — it ships pre-built binaries for the channel/platform
  combo and picks compatible versions. `pip` can do this with wheels
  too, but its solver is weaker; on Apple Silicon especially, pip
  occasionally picks an incompatible combination and produces a
  silently-broken env.
- **Cross-platform reproducibility.** A conda `environment.yml`
  exported with `--from-history` lists only the packages you explicitly
  installed, with version constraints. Recreating that env on a Linux
  machine produces the equivalent env there. `pip freeze` outputs lock
  every transitive dep at a specific version, which makes the export
  brittle across platforms.

The [`python/`](../python/) section covers the conda discipline in
detail: `--from-history` exports, channel priority (`conda-forge` over
`defaults`), the `libmamba` solver, and the never-pip-install-globally
rule.

**What Conda is bad at:**

- **CLI tools that aren't Python.** A `conda install ripgrep` exists
  but the package lags and only works inside the active env. Use
  Homebrew.
- **System-wide tooling.** Anything that wants to be on `$PATH`
  regardless of which env is active (`git`, `tmux`, `nvim`) belongs in
  the OS-tools layer, not in a conda env.
- **Auto-activate base.** Conda's installer offers to auto-activate
  the `base` env on every shell startup. Decline. An always-active
  conda env pollutes every shell with conda's Python and libraries,
  and the system Python you wanted is shadowed before you've made any
  conscious choice.

### Nix + Home Manager — the declarative-config layer

Use Nix + Home Manager for the part of your machine that *should be the
same everywhere*: shell aliases, environment variables, git config,
fzf/bat/ripgrep configs, anything you'd write into a dotfile and
expect to work the same on macOS and Linux.

**The model:** you write a single `~/.config/home-manager/home.nix`
file that declaratively describes your user environment — aliases,
env vars, program configs (`programs.bat.settings`,
`programs.git.settings`), packages to install in your user profile.
Running `home-manager switch` realizes that config: it generates the
files in `~/.config/`, links the right binaries into
`~/.nix-profile/bin/`, and records the result as a *generation* you
can roll back to.

**Why Nix and not just YADM/Stow/chezmoi?** Those tools are
*file-tracking* — they version-control your dotfiles and symlink them
into place. Useful, but they don't *generate* config. Home Manager
generates: you write `programs.git.settings.commit.gpgSign = true;` in
Nix syntax, and Home Manager produces the equivalent
`[commit]\ngpgsign = true` block in `~/.config/git/config`. The
generated output is consistent across machines because the input is
declarative.

**The cross-platform payoff is the real win.** A `home.nix` written on
macOS works on Linux (Ubuntu, Mint, Fedora) with the same syntax. The
underlying nixpkgs adapts: `programs.bat.enable = true;` installs `bat`
on either platform via the right channel. Shell aliases written in
`home.nix` show up identically in every machine's `~/.config/...`
output.

The [`nix/`](../nix/) section ships a partial `home.nix.example` as a
starting skeleton — git config, aliases, program configs, env vars,
and a deliberately empty `home.packages` list with a "start with zero,
add as needed" stance.

**What Nix is bad at:**

- **GUI apps on macOS.** Nix can technically install GUI apps via
  `nix-darwin`, but the integration with macOS's app launchers
  (Spotlight, Launchpad, Dock) is rougher than Homebrew Cask. Casks
  are the macOS-native path; Nix is right for CLI and config.
- **Apps with frequent updates.** Nixpkgs commits to a release channel;
  updates land on a release cadence, not continuously. For
  fast-moving GUI apps (browsers, editors), Homebrew Cask updates
  faster.
- **Discoverability.** Nix's syntax is its own language. The
  `programs.<tool>.settings.<key>` namespace is great when you know
  the tool ships a Home Manager module; less great when you have to
  search nixpkgs to find out whether one exists.

### pip — the avoid case

pip is the Python-native package installer, and on the system Python
or any Homebrew Python it's the *wrong tool*. Use pip only *inside*
a project's conda env (where it shares the env's site-packages and
gets isolated alongside everything else), or via `pipx` for installing
end-user Python applications (like `black`, `httpie`, `youtube-dl`)
that should be on `$PATH` but isolated from each other and from
project envs.

**Why pip-globally is the wrong answer:**

- **It pollutes system Python.** A `pip install --user requests`
  installs requests into `~/.local/lib/python3.x/site-packages/`,
  which becomes visible to every Python on the machine — including
  conda envs that didn't ask for it. Cross-env pollution.
- **It can't manage dependencies between projects.** Two projects
  needing different versions of the same library? pip in the global
  Python has to pick one. Conda envs solve this trivially.
- **`pip install` globally without `--user` requires
  `--break-system-packages`** on modern macOS and most Linux distros,
  because the OS Python is owned by the system package manager and
  user-installed packages risk breaking the OS. The flag name is a
  warning: if you're typing it, you've stepped outside what the tool
  was designed for.

The two legitimate pip use cases:

- **`pip install <library>` *inside an activated conda env*** — this
  is fine. The env's pip installs into the env's site-packages, in
  isolation, and `pip freeze` inside the env reports just that env's
  state. Use this for libraries that aren't in conda-forge but are
  on PyPI.
- **`pipx install <application>`** for Python-written CLI tools
  (`black`, `httpie`, `ruff`, `awscli`, etc.) that should be globally
  callable. `pipx` puts each one in its own isolated venv and links
  the entry-point onto `$PATH`. Same isolation guarantee as conda
  envs, but for end-user apps instead of project libraries.

See [`python/README.md`](../python/) for the deeper conda+pip
discipline.

---

## Footguns — failures at the layer boundaries

The footguns aren't inside any single manager; they're at the
boundaries between layers, where one manager assumes the layer below
it is in a state the previous step didn't actually produce.

### 1. `pip install` globally (the wrong-layer footgun)

Already covered above; it's the most common failure mode and worth
naming separately. The diagnostic:

```bash
# Are there pip-installed packages outside your conda envs?
ls ~/.local/lib/python3.*/site-packages/ 2>/dev/null
# Empty or missing = clean. Populated = pip leakage.
```

**Fix:** move the relevant packages into a conda env (`conda activate
<env> && pip install <pkg>`) or, for CLI applications, into pipx (`pipx
install <pkg>`). Then remove the leaked installs:

```bash
pip uninstall <pkg>   # or just delete ~/.local/lib/python3.*
```

### 2. Homebrew Python vs Conda Python

Homebrew installs its own Python (`brew install python` or as a
dependency of another formula). Conda installs its own Python (one per
env, plus the base). On a developer machine with both, three different
`python3` binaries exist: system, Homebrew, and conda. Whichever is
first on `$PATH` wins.

**Symptom:** `python3 -c "import numpy"` works when a conda env is
active but fails in a base shell — yet you swear you installed numpy.
The numpy is in the conda env, but `python3` in the base shell is
Homebrew's, which doesn't see it.

**Diagnostic:**

```bash
which -a python3
# Shows all python3 binaries on $PATH, in order. First match wins.

# In a base shell (no conda env active):
type -a python3
```

**Fix:** This is normal once you understand the layering — Homebrew
Python and conda Python coexist on purpose. The rule is *only call
`python3` inside a conda env*. For one-off scripts that need to work
in any shell, write a shebang that points at a specific Python
explicitly:

```bash
#!/usr/bin/env python3       # honors active env (or Homebrew if none)
# vs
#!/Users/you/miniconda3/envs/myproj/bin/python3   # always this env
```

### 3. Home Manager clobbering hand-edited configs

You hand-edited `~/.config/git/config` to add a new alias. You ran
`home-manager switch` for an unrelated change. The git alias is gone.

This is Home Manager doing its job correctly. The file in
`~/.config/git/config` is *generated* from `home.nix` on every
`switch`. Any hand-edit gets overwritten. The fix is to move the alias
into `home.nix`'s `programs.git.aliases` and re-run `switch`.

**Symptom:** Config edits disappear after a `home-manager switch`.

**Diagnostic:**

```bash
# Is this file Home-Manager-managed?
ls -la ~/.config/git/config
# If it's a symlink into /nix/store/... — yes, generated.
```

**Fix:** Move the edit into `home.nix`. The [`nix/`](../nix/) section
covers the `programs.git.settings` and `programs.git.aliases`
patterns.

### 4. Conda-installed Node vs NVM Node

Conda offers `conda install nodejs` inside an env. NVM offers a
separate, per-shell Node version. On a machine with both, the active
conda env's `node` shadows NVM's `node` when the env is active. Worse:
conda's `node` won't have access to globally-installed npm packages
that you set up under NVM.

**Symptom:** `npm list -g` shows different packages depending on
whether a conda env with nodejs is active.

**Diagnostic:**

```bash
type -a node
which -a npm
```

**Fix:** Pick one. The repo's convention is NVM for Node — leave conda
out of the Node business. If a project genuinely needs both Python and
Node together, use NVM for Node and conda for Python; don't conda
install nodejs into the env.

### 5. NVM globals lost across version switches

Not a layer-boundary footgun (it's purely an NVM thing), but worth
flagging here since the [`node/`](../node/) section covers it in
depth. When you `nvm install <new-version>`, the new version starts
fresh — globally-installed npm packages from the previous version
aren't carried over.

**Fix:** Use `nvm install <new> --reinstall-packages-from=<old>` to
copy globals at install time, or `nvm reinstall-packages <old>` after
the fact.

---

## The escape hatch — when none of these fit

Sometimes the right answer isn't any of the four managers. A
vendor-specific GUI app that Homebrew doesn't carry (or carries a
stale version of), an embedded toolchain that ships only as a `.pkg`
installer, an Electron app distributed only as a `.dmg`. The honest
fallback is the vendor's own installer.

The rule for using a vendor installer well:

- **Check Homebrew first.** `brew search <app>` and `brew search
  --cask <app>`. If the cask exists *and* is current, prefer it.
- **Check Nix.** `nix search nixpkgs <app>`. Same logic — if it's
  there and current, prefer it.
- **If neither has it, or both lag the upstream by a significant
  margin, use the vendor installer.** Download from the official
  source, install, and *write down* where the binaries landed (`which
  <tool>` after install) so future-you knows to check there during a
  PATH audit.

This is the genuinely-out-of-the-four-managers case. It's a real and
legitimate path; the layered approach in the rest of this essay
doesn't pretend otherwise. It just keeps the case rare.

---

## What's not in this essay

- **Windows package managers.** `scoop`, `winget`, and `chocolatey`
  are the windows equivalents of the brew/nix/conda layering, with
  their own tradeoffs. The principles in this essay (system at the
  bottom, OS tools above, declarative config above that, per-project
  isolation on top) transfer — the specific tools don't.
- **Snap and Flatpak as primary.** Both ship Linux GUI apps in
  sandboxes. Useful for end-user apps (Slack, VS Code, Spotify) where
  the sandbox is a feature, not a bug. Not a substitute for `apt`/`dnf`
  at the OS-tools layer. See [`installation-order.md`](installation-order.md)
  for the per-distro recommendation.
- **Language-version managers beyond NVM and rustup.** `pyenv`, `asdf`,
  `mise`, `rbenv`, `gvm`, `sdkman` — same shape as NVM (per-shell
  version switching for a single language), different tools. The
  layering principle treats all of them as language-runtime-layer
  tools, sitting alongside Conda for Python and NVM for Node.
- **System package manager deep-dives.** This essay treats Apple CLT,
  apt, dnf, and pacman as the OS-base layer without saying much about
  any of them. They're not the layer you compose your daily workflow
  from. [`installation-order.md`](installation-order.md) covers the
  step-by-step for getting them set up on a fresh machine.
- **Docker as a "manager".** Docker doesn't fit the layering frame —
  it's a virtualization tool, not a package manager. A
  containerized dev environment can replace several of the layers
  above for a given project, but the comparison is structural enough
  to deserve its own essay, not a paragraph here.

---

## Cross-references

- [`packages/`](../packages/) — the curated `Brewfile.macos` + Debian
  `apt-packages.txt` that materialize the OS-tools layer
- [`python/`](../python/) — conda discipline (`--from-history`,
  channel priority, libmamba, never-pip-install-globally)
- [`node/`](../node/) — NVM lazy-load + the globals-lost-on-switch
  footgun
- [`nix/`](../nix/) — Home Manager `home.nix.example` skeleton + the
  declarative-config layer in practice
- [`docs/installation-order.md`](installation-order.md) — the order in
  which to install these managers on a fresh machine
- [`docs/path-management.md`](path-management.md) — how PATH ordering
  enforces the layering (operator-first → system-last)
- [`docs/shell-load-order.md`](shell-load-order.md) — which init file
  triggers each manager's activation hook

---

**Closing thought:** The reason "Homebrew vs Conda vs Nix" keeps being
asked as a competition is that the managers look interchangeable from
the outside — they all install software, they all have a CLI, they all
have config files — so the natural question is which one is best. It
works for a while. The friction shows up when the wrong manager gets
stretched to cover a layer it wasn't built for — Homebrew installing
Python libraries that conflict with conda, pip installing globally
because the user doesn't know about pipx, Home Manager fighting
hand-edited configs. The fix isn't to learn deeper tricks in the
chosen manager; it's to step back, name the layer, and use the
manager built for it. Once the layers are clear, the question
"which manager?" stops being interesting.
