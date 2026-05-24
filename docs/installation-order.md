# Installation order — pick the right manager, in the right sequence

> Most setup-from-scratch pain on macOS or Linux isn't from picking the wrong
> tools. It's from installing them in the wrong order, with the wrong manager,
> and then spending a weekend untangling the result.

This is the essay version of Design Principle #1 from the main README:
*package managers exist for a reason — use them, in the right order.*

The principle sounds obvious. The application isn't. Most developers learn
one package manager (the first one they were told to install), then reach
for it for everything. The result is `pip install`s leaking into system
Python, `npm install -g` polluting `/usr/local`, and a `~/.zshrc` that's
half curated and half historical accident.

This guide covers what to install with what, and — more importantly — in
what sequence on a fresh machine.

---

## The short answer (TL;DR)

On macOS:

1. **Apple's CLT** (`xcode-select --install`) — needed by almost every other manager
2. **Homebrew** — the foundation for CLI tools, GUI apps, language toolchains
3. **Conda (Miniconda)** — for Python work, installed via Homebrew cask
4. **NVM** — for Node.js, installed via Homebrew (then activated per-shell)
5. **Nix + Home Manager** — last, for declarative cross-platform configs
6. **Language-specific managers** (rustup, sdkman, etc.) — as needed

On Debian/Ubuntu:

1. **`apt update && apt upgrade`** — start from a clean baseline
2. **Build essentials** (`build-essential`, `git`, `curl`) — the foundation
3. **`apt install`** for everything in the system's repos
4. **NodeSource or NVM** for Node — Ubuntu's `nodejs` package lags
5. **Conda (Miniconda)** — manual install from miniconda.com
6. **Nix + Home Manager** — last, same as macOS

On other Linux distros — same shape, different commands:

| Distro family | Package manager | Build-tools meta-package | App-bundle option |
|---------------|-----------------|--------------------------|-------------------|
| Debian, Ubuntu, Mint, Pop!_OS | `apt` | `build-essential` | Snap, Flatpak |
| Fedora, RHEL, Rocky, Alma | `dnf` | `@development-tools` group | Flatpak (preferred), Snap |
| Arch, Manjaro, EndeavourOS | `pacman` + AUR helper | `base-devel` | Flatpak; AUR for almost everything |
| openSUSE | `zypper` | `-t pattern devel_basis` | Flatpak |

The conceptual sequence (build tools → system packages → Node → Conda → Nix)
is identical. Only the specific package-manager invocations differ.

The rest of this essay is *why* this order, and what goes wrong when you
deviate.

---

## Why order matters

Package managers are not equal peers. They have an implicit dependency
graph:

- **Homebrew on macOS depends on Apple's CLT** for the C compiler and
  basic build tools. Installing brew without CLT fails on the first
  formula that compiles from source.
- **Conda is a Python distribution** that ships its own Python, its own
  libraries, and a solver. If you install conda *after* a system Python
  is already on your `$PATH`, conda's Python comes second by default
  and the wrong one wins.
- **NVM is a shell function**, not a binary. It rewrites `$PATH` per-shell
  to point at the active Node version. If you install Node via Homebrew
  *and* NVM, both will appear on `$PATH` and the one that loaded last
  wins — which is rarely the one you wanted.
- **Home Manager rewrites `~/.config/`** on every `home-manager switch`.
  If you've hand-edited `~/.config/git/config` or `~/.config/bat/config`
  before activating Home Manager, your hand edits get clobbered the
  first time you run `switch`.

Each of these failures has the same root cause: a manager assumed
something about the state of the machine that wasn't true when it ran.
The fix is to install in an order where each manager's assumptions are
satisfied by the previous step.

---

## macOS, step by step

### Step 1 — Apple's Command Line Tools

```bash
xcode-select --install
```

This installs `clang`, `make`, `git` (Apple's bundled version, ~2 major
versions behind upstream), and the macOS SDK headers. Nothing else
works without it.

You can install full Xcode from the App Store instead, but it's a 30GB
download where you needed 3GB of headers. Stick with the CLT-only path
unless you're shipping iOS apps.

### Step 2 — Homebrew

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

After installation, on Apple Silicon Macs you need to add Homebrew to
your shell init — the installer doesn't do this for you on first run.
Add to `~/.zprofile`:

```zsh
eval "$(/opt/homebrew/bin/brew shellenv)"
```

(On Intel Macs, replace `/opt/homebrew` with `/usr/local`.)

This is the single most common newcomer footgun on Apple Silicon. The
installer prints a hint about it; people skip past, then wonder why
`brew install <anything>` fails in a new terminal. The hint matters.

### Step 3 — Restore your Brewfile (if you have one)

If you're rebuilding a known-good machine and have a Brewfile from
the previous one, restore it now:

```bash
brew bundle --file=packages/Brewfile.macos
```

This step is why the [`packages/`](../packages/) section ships a curated
Brewfile — restoring 37 hand-picked formulae is cheaper than re-running
the curation thought process from scratch.

### Step 4 — Conda (via Homebrew cask)

```bash
brew install --cask miniconda
conda init zsh        # adds conda init block to ~/.zshrc
```

Restart your shell. Confirm:

```bash
which python3   # should NOT be conda's python yet — no env active
conda --version
```

By default after this step, conda is installed but no environment is
active. `python3` still resolves to Homebrew's system Python. This is
correct. Activate environments per-project with `conda activate <env>`;
don't auto-activate `base` (it pollutes every shell with conda's
libraries).

The `--cask miniconda` form puts conda's files under
`/opt/homebrew/Caskroom/miniconda/` — Homebrew-managed, so removal is
clean. The alternative is the official installer from miniconda.com,
which puts files in `~/miniconda3/` and requires manual cleanup if you
ever uninstall.

See [`python/`](../python/) for the conda discipline that goes after this
step (environments, `--from-history` exports, never-pip-install-globally).

### Step 5 — NVM (via Homebrew, plus shell hook)

```bash
brew install nvm
mkdir ~/.nvm
```

Then add to `~/.zshrc` — and importantly, *not* to `~/.zshenv`:

```zsh
export NVM_DIR="$HOME/.nvm"
# Lazy-load: only sources NVM when `nvm`, `node`, `npm`, or `npx` is called
nvm() { unset -f nvm node npm npx; source $(brew --prefix nvm)/nvm.sh; nvm "$@"; }
node() { unset -f nvm node npm npx; source $(brew --prefix nvm)/nvm.sh; node "$@"; }
npm() { unset -f nvm node npm npx; source $(brew --prefix nvm)/nvm.sh; npm "$@"; }
npx() { unset -f nvm node npm npx; source $(brew --prefix nvm)/nvm.sh; npx "$@"; }
```

Then install a Node version:

```bash
nvm install --lts
nvm alias default lts/*
```

The lazy-load pattern matters. NVM's default `source nvm.sh` adds
~600ms to every new shell. The lazy-load wrapper above replaces itself
with the real NVM the first time you invoke `node` or `npm`. Cold shells
stay fast; the cost is paid once per shell session, only if you actually
use Node.

See [`node/`](../node/) for the full lazy-load explanation and the
"globals get lost on version switch" footgun.

### Step 6 — Nix + Home Manager (last, for a reason)

This step is intentionally last. Home Manager is a *declarative overlay*
on top of everything you've already installed. Running it before Homebrew
and Conda exist means it has nothing to overlay onto.

```bash
sh <(curl -L https://nixos.org/nix/install) --daemon
# Restart shell so the Nix daemon's environment loads
nix-channel --add https://github.com/nix-community/home-manager/archive/master.tar.gz home-manager
nix-channel --update
nix-shell '<home-manager>' -A install
```

Then drop your `home.nix` (see [`nix/home.nix.example`](../nix/home.nix.example))
into `~/.config/home-manager/home.nix` and activate:

```bash
home-manager switch
```

This generates symlinks under `~/.config/` pointing into the Nix store.
Anything Home Manager manages is now declarative — edit `home.nix`,
re-run `switch`, get the new state.

See [`nix/`](../nix/) for the load-order footgun (Home Manager's
`aliases.sh` loads LAST in your shell init, which means its aliases
win over anything in your `.zshrc` — discovered by surprise more often
than not).

### Step 7 — Language-specific managers, as needed

Only install these when you have a project that needs them:

- **rustup** — for Rust (`curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh`)
- **sdkman** — for Java/JVM stack
- **pyenv** — almost never; conda handles Python version management
- **rbenv / asdf / mise** — pick one for everything-versioning, or none

The discipline: every version manager adds 100–300ms to shell startup
unless you lazy-load it. Most people install three of these "to be
ready" and then never use them. Don't.

---

## Debian/Ubuntu, step by step

The order is similar in shape but different in detail. Linux's package
ecosystem is more uniform (apt for everything system-level) and more
fragmented (every language ships its own manager because apt versions
lag).

### Step 1 — Update apt, install build essentials

```bash
sudo apt update && sudo apt upgrade -y
sudo apt install -y build-essential git curl wget ca-certificates
```

`build-essential` pulls in `gcc`, `make`, `libc-dev`, and the headers
most other installs need to compile native modules.

### Step 2 — Restore from apt-packages.txt (if you have one)

```bash
awk '!/^[[:space:]]*#/ && NF { sub(/#.*/, ""); print $1 }' packages/apt-packages.txt \
    | xargs sudo apt install -y
```

This is why [`packages/apt-packages.txt`](../packages/apt-packages.txt)
ships an `awk` pipeline rather than a `grep -v`: inline comments after
package names get stripped correctly.

### Step 3 — Node.js (NVM or NodeSource, not apt)

Ubuntu's `nodejs` package in the default repos is usually 2+ major
versions behind. Either:

```bash
# Option A: NodeSource for the system Node
curl -fsSL https://deb.nodesource.com/setup_lts.x | sudo -E bash -
sudo apt install -y nodejs

# Option B: NVM for per-project versions (matches macOS setup)
curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.0/install.sh | bash
```

NVM is the better long-term choice if you work across multiple Node
projects with different version requirements. NodeSource is fine for
"one system Node, mostly stable."

### Step 4 — Conda (manual install, not apt)

apt doesn't ship Miniconda. Install from the official script:

```bash
curl -O https://repo.anaconda.com/miniconda/Miniconda3-latest-Linux-x86_64.sh
bash Miniconda3-latest-Linux-x86_64.sh
# Accept defaults; let the installer add the init block to ~/.bashrc or ~/.zshrc
```

### Step 5 — Nix + Home Manager

Same as macOS step 6. Identical commands, identical workflow.

---

## Other Linux distros — reference

> **Reference, not instruction.** The commands below are the canonical
> starting points for other major distros, drawn from each ecosystem's
> documentation. For the platforms this repo has actually been tested on,
> see the Tested-on matrix in the main [README](../README.md#tested-on).
> For any distro not in that matrix, verify against your distro's docs
> before relying on the snippets here.

The conceptual install order — system update → build tools → system packages
→ Node → Conda → Nix — is the same everywhere. Only the package manager
commands change. Each ecosystem also has its own conventions worth knowing.

### Fedora / RHEL / Rocky / Alma — `dnf`

Fedora's package manager. Recent Fedora releases ship **DNF5** as the
default, which changed some syntax from the older `dnf4`. If a command
below fails on an older release, the legacy `dnf groupinstall "Development
Tools"` form is the most likely substitute. Check `dnf --version` if
you're unsure.

```bash
# System update
sudo dnf update -y

# Build essentials (Fedora's equivalent of build-essential)
sudo dnf install -y @development-tools git curl

# Most CLI tools — same names as on apt, mostly
sudo dnf install -y ripgrep fd-find bat fzf zoxide

# Node via NodeSource (Fedora's bundled nodejs lags less than Ubuntu's,
# but NodeSource is still the standard for current LTS)
curl -fsSL https://rpm.nodesource.com/setup_lts.x | sudo -E bash -
sudo dnf install -y nodejs
```

A few naming differences from apt to watch for: `fd` is `fd-find`,
`bat` is `bat` (not `batcat` — different from Ubuntu's quirky rename),
build tools come from the `@development-tools` group (the `@` prefix is
DNF's group syntax). Fedora generally has more recent versions than
Ubuntu LTS for any given tool — the tradeoff is shorter release cycles
(~6 months vs Ubuntu's 2-year LTS cadence).

### Arch / Manjaro / EndeavourOS — `pacman` + AUR

Arch's package manager is `pacman`. The official repos are smaller than
apt's or dnf's, but the Arch User Repository (**AUR**) covers
essentially everything else — community-maintained build recipes you
can install via a helper.

```bash
# System update (Arch is rolling-release — update often)
sudo pacman -Syu

# Build essentials and git
sudo pacman -S --needed base-devel git

# Most CLI tools — Arch usually has the latest version
sudo pacman -S --needed ripgrep fd bat fzf zoxide nodejs npm

# Install an AUR helper — yay is the most popular, paru is the
# Rust-based alternative. Bootstrap once via makepkg:
git clone https://aur.archlinux.org/yay-bin.git
cd yay-bin
makepkg -si       # builds and installs; do NOT run with sudo
```

The AUR discipline matters: every AUR install runs a community-supplied
build script (`PKGBUILD`) on your machine. Helpers like `yay` and `paru`
print the PKGBUILD diff before each install; read it. Don't skim. The
sandbox-style protections that apt and dnf give you via signed repos
don't exist for AUR — you're trusting the maintainer of each package.

Once `yay` is installed, it's a drop-in pacman replacement that also
knows about AUR:

```bash
yay -S spotify          # installs from AUR
yay -Syu                # updates everything (official + AUR)
```

**Never run an AUR helper with `sudo`.** It will prompt for elevation
when it actually needs it (during the final `pacman -U` step). Running
the whole helper as root means makepkg builds as root, which the
maintainers explicitly refuse to support.

### openSUSE — `zypper`

```bash
# System update
sudo zypper refresh
sudo zypper update

# Build essentials
sudo zypper install -t pattern devel_basis
sudo zypper install git curl

# CLI tools
sudo zypper install ripgrep fd bat fzf zoxide
```

`zypper`'s patterns are openSUSE's equivalent of dnf's groups — bundles
of related packages installed together. `devel_basis` is the C/C++
toolchain bundle.

### Flatpak — cross-distro app delivery

Flatpak is a parallel ecosystem to your distro's native package
manager, specifically for **desktop applications** (GUI apps with
their own dependencies). It works the same way on every distro:

```bash
# Install flatpak itself (varies by distro):
sudo apt install flatpak              # Debian/Ubuntu
sudo dnf install flatpak              # Fedora
sudo pacman -S flatpak                # Arch

# Add Flathub (the main app repository)
flatpak remote-add --if-not-exists flathub \
    https://flathub.org/repo/flathub.flatpakrepo

# Install an app (use Flathub IDs from flathub.org)
flatpak install --user flathub org.mozilla.firefox
flatpak install --user flathub com.spotify.Client
```

Apps install to `~/.local/share/flatpak/` (per-user, `--user` flag) or
`/var/lib/flatpak/` (system-wide, default). The `--user` install is
usually what you want — no `sudo` needed, no system pollution. Flatpak
apps run in a Bubblewrap sandbox with curated permissions, so they're
isolated from each other and from the host filesystem by default.
Permission grants for things like home-directory access can be managed
through Flatseal (a Flatpak app itself).

**Where Flatpak fits in this essay's install order:** after your
package manager's basics are set up (steps 1–2 of any distro), Flatpak
is a parallel install path for GUI apps that don't have native
packages, or where you want a newer version than the distro ships.
It does NOT replace the native package manager for CLI tools or
language toolchains — keep those in apt/dnf/pacman/conda where they
belong.

### Snap — Canonical's alternative

Worth mentioning for completeness. Snap is Ubuntu's bundled
alternative to Flatpak — pre-installed on Ubuntu, available on most
other distros via apt/dnf. Both formats solve the same problem
(sandboxed cross-distro apps) with different tradeoffs (Snap is
centralized via the Snap Store; Flatpak is federated and the community
default outside Ubuntu).

Pick one for your machine and stick with it. Running both works but
duplicates runtime overhead and confuses package discovery.

---

## What goes wrong when you deviate

The most common deviations, in rough order of frequency:

**1. Installing pip packages globally on system Python.**

```bash
pip install requests        # DON'T do this on system Python
```

This installs into `/usr/lib/python3.x/site-packages/` or
`/opt/homebrew/lib/python3.x/site-packages/`. The next time the system
updates Python, everything you installed is orphaned. The next time apt
or Homebrew updates a system tool that depends on `requests`, your
hand-installed version creates a version conflict.

Use a conda env or a project venv. Always. The error message in modern
Python ("externally-managed-environment") is trying to save you.

**2. `npm install -g` before NVM is set up.**

`npm install -g typescript` puts the package under
`/opt/homebrew/lib/node_modules/` (or wherever the system Node is). When
you later switch to NVM, the new Node has its own global directory and
nothing you installed before is visible. Same orphaning problem as pip.

Install global npm packages *after* NVM is the source of truth for Node.

**3. Editing `~/.config/` files before Home Manager exists.**

Home Manager owns `~/.config/git/config`, `~/.config/bat/config`,
`~/.config/ripgrep/config`, and whatever else you declare in `home.nix`.
The first `home-manager switch` replaces those files with symlinks into
the Nix store. Hand edits made before that point disappear.

The workflow that doesn't bite: edit `home.nix`, run `switch`, then
read the generated file to confirm. Don't edit the generated file
directly — your edit will survive until the next `switch`, then vanish.

**4. Installing Homebrew without adding it to the shell init.**

Apple Silicon defaults to `/opt/homebrew` (not `/usr/local`), and
`/opt/homebrew/bin` is not on the default `$PATH` of a fresh macOS
install. The Homebrew installer's last screen tells you to add the
`shellenv` line; people miss it. Then `brew install` works in the
installer's terminal but not in any new one. Then panic.

The fix is the `eval "$(/opt/homebrew/bin/brew shellenv)"` line from
Step 2 above, added to `~/.zprofile`.

**5. Skipping Homebrew's restart-the-shell prompt.**

After `conda init zsh`, `nvm install`, or any installer that modifies
your `~/.zshrc`, the changes don't take effect in the current shell.
Either `source ~/.zshrc` or open a new terminal. Verification commands
run in the old shell give misleading results.

---

## What's not in this essay

- **Language-specific package managers in depth** (Cargo, Maven, Gradle,
  Poetry, pnpm, etc.) — each is a deep dive on its own; this essay
  stops at the system level
- **Docker as a package manager** — different problem space (sandboxing,
  not installation)
- **Homebrew bottle vs source compilation** — internal detail; the
  installer handles it

---

## Cross-references

- [`packages/`](../packages/) — Brewfile and apt-packages.txt for steps 3 and 2
- [`python/`](../python/) — conda discipline that follows Step 4 (macOS) / Step 4 (Linux)
- [`node/`](../node/) — NVM lazy-load pattern from Step 5 (macOS) / Step 3 (Linux)
- [`nix/`](../nix/) — Home Manager setup that follows Step 6 (macOS) / Step 5 (Linux)
- [`docs/package-manager-decision.md`](package-manager-decision.md) — when to use which manager (the *decision*, separate from the *order*)

---

**Closing thought:** Most "why is this broken?" debugging eventually traces
back to a package installed in the wrong place by the wrong manager.
Spending an extra 30 minutes on first install to do it in order saves
many hours of confused debugging later. The order isn't arbitrary —
each step assumes the previous ones are done. Follow the sequence and
most of the failure modes simply don't exist for you to debug.
