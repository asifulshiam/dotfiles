# node/ — Node.js via NVM (with lazy loading)

> **TL;DR:** Node.js version management turns "I need Node 20 for this project but Node 18 for that one" from a problem into a single command. This section recommends **NVM** (Node Version Manager) over Homebrew Node, system Node, or version-locked tooling — and ships a lazy-loaded shell integration so NVM's slow startup doesn't tax every new terminal. **Skip this section if** you only ever use one Node version and Homebrew/apt's package is enough. **Stay if** you work across projects with different Node requirements, or want to test code against multiple versions without juggling installs.

No config files ship in this section — NVM's setup is two snippets that live in your shell rc (already covered in `shell/`). This README explains *why* NVM, *how* the lazy-load works, and *the two footguns* you'll hit if you don't know about them in advance.

---

## Why NVM (and not the alternatives)

| Approach | Why it falls short |
|----------|--------------------|
| **System Node** (built into Linux distros) | Usually 2–3 versions behind. macOS doesn't ship Node at all. Updates tied to OS update cycle. |
| **Homebrew Node** (`brew install node`) | One Node version at a time. Switching means uninstall + reinstall. Locks you to whatever version Homebrew last updated to. Fine for "I just need Node existing" — wrong for active dev work. |
| **NVM** (`nvm install 20 && nvm use 20`) | Multiple versions side-by-side. Per-shell version switching. Per-project `.nvmrc` files for auto-switching. The de facto standard for a reason. |
| **fnm** (Rust rewrite of NVM) | Faster than NVM (~5–10x on shell startup). Compatible with `.nvmrc`. Worth considering if NVM's startup time bothers you even with lazy-load. |
| **Volta** | More opinionated — pins tool versions per project, not just Node. Good for teams enforcing consistency. Heavier mental model than NVM. |

**Recommendation:** Start with NVM. Move to fnm if NVM's startup feels heavy even after lazy-loading. Volta if you're standardizing a team's tooling.

---

## Install

### macOS — install NVM via the official script, NOT Homebrew

```bash
# Official install script — writes to ~/.nvm
curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.1/install.sh | bash
```

Then restart your shell (or `source ~/.zshrc`). Verify:

```bash
nvm --version       # should print 0.40.1 or whatever version you installed
```

**Why not `brew install nvm`?** Homebrew's NVM formula puts NVM at `/opt/homebrew/opt/nvm/nvm.sh` (Apple Silicon) or `/usr/local/opt/nvm/nvm.sh` (Intel) — NOT the standard `~/.nvm` path that every NVM tutorial assumes. Result: every guide you read fails until you reverse-engineer the path. Use the official script and let NVM live at `~/.nvm` like the rest of the world expects.

### Linux

```bash
# Same official script
curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.1/install.sh | bash
```

`apt install nvm` does NOT exist as a maintained package on Debian/Ubuntu. Use the script. If you see an `nvm` package in apt, it's a different tool with the same name — don't install it.

### Install a Node version

```bash
nvm install --lts          # latest LTS (Long-Term Support) release
nvm install 20             # latest 20.x
nvm use 20                 # activate it in the current shell
nvm alias default 20       # make 20 the default for new shells
```

Confirm:

```bash
node --version             # v20.x.x
npm --version              # 10.x.x (bundled with Node)
which node                 # /Users/<you>/.nvm/versions/node/v20.x.x/bin/node
```

---

## The lazy-load pattern (why and how)

### The problem

NVM's standard install adds two lines to your `~/.zshrc`:

```bash
export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"
```

That second line sources `nvm.sh`, which is ~3,500 lines of bash. It runs **every time you open a new shell**. On most machines that's 300–800ms per shell startup — enough to make new terminal tabs feel sluggish, especially with Powerlevel10k or other rich prompts compounding the wait.

The worst part: you usually don't *need* NVM loaded. Most shell sessions don't touch Node at all (editing config files, browsing directories, running git commands). The 800ms tax applies regardless.

### The fix — lazy loading

Replace the standard sourcing with a function that defers `nvm.sh` until you actually call `nvm`, `node`, `npm`, or `npx`. The function is in this repo's `shell/zshrc` (look for the `# NVM lazy-load` block).

The mechanism:

1. On shell startup, define stub functions for `nvm`, `node`, `npm`, `npx`
2. When any stub is called for the first time, unset the stubs, source `nvm.sh` for real, and invoke the original command
3. Subsequent calls hit the real NVM directly — no overhead

Result: new shells open instantly. First `node` call in a session has the usual NVM load time. Every subsequent call in that session is full-speed.

**Bonus:** if a shell session never touches Node, NVM never loads. Many sessions, zero NVM cost.

---

## Two footguns

### Footgun 1 — switching Node versions loses your global npm packages

Global npm packages (installed with `npm install -g <pkg>`) are stored per-Node-version, under `~/.nvm/versions/node/v<VERSION>/lib/node_modules/`. When you switch Node versions with `nvm use`, the global packages from the *previous* version do NOT transfer.

Demonstration:

```bash
nvm use 18
npm install -g typescript          # installs into v18's globals
npm ls -g --depth=0                # shows typescript
nvm use 20
npm ls -g --depth=0                # typescript is GONE
```

This catches everyone the first time. Two ways to handle it:

**Before switching versions, capture your globals:**

```bash
npm ls -g --depth=0 --json | jq -r '.dependencies | keys[]' > ~/npm-globals.txt
nvm install 22
nvm use 22
xargs npm install -g < ~/npm-globals.txt
```

**Or use `nvm reinstall-packages`:**

```bash
nvm install 22 --reinstall-packages-from=20
```

NVM has this built in for exactly this reason. The `--reinstall-packages-from` flag installs all globals from the named version into the new one as part of the install.

### Footgun 2 — NVM temporarily prepends to PATH (and that's fine)

After you call `nvm use 20`, your PATH gets `~/.nvm/versions/node/v20.x.x/bin` inserted at the front. This is **expected and benign** — NVM has to put its Node ahead of any other `node` binary on the system for `node` and `npm` to resolve to the chosen version.

If you have a custom `~/bin` directory or other PATH discipline, you'll see your prized position-1 entry get bumped to position 2 in any shell where NVM has been activated. Don't fight it — that's how NVM works. The shell/zshrc lazy-load means this only happens AFTER you actively use Node; fresh shells stay clean.

To verify your PATH order in a clean state:

```bash
exec zsh                   # fresh shell, NVM not yet activated
echo $PATH | tr ':' '\n'   # see your real PATH order
```

Then in a shell after `node --version` has run, you'll see the NVM prepend. Both are correct for what they are.

---

## Per-project Node versions with `.nvmrc`

Drop a single-line file named `.nvmrc` at your project root:

```bash
echo "20" > .nvmrc
```

Then anyone (you in three months, a collaborator) can `cd` into the project and run:

```bash
nvm use                    # reads .nvmrc, activates that version
```

If they don't have that version installed yet:

```bash
nvm install                # reads .nvmrc, installs that version
```

For automatic switching on `cd`, see the [NVM docs section on auto-switching](https://github.com/nvm-sh/nvm#deeper-shell-integration) — there's a hook function that triggers `nvm use` whenever you change into a directory with `.nvmrc`. Not enabled by default in this repo's shell config because it adds another small startup cost; opt in if the `nvm use` muscle memory bothers you.

---

## What's not here

- npm/yarn/pnpm preferences — pick one and stick with it; the repo doesn't ship a recommendation
- Node-specific `.npmrc` config — most projects don't need a custom one
- Volta or fnm configs — see "Why NVM" above for when those tools fit better; their docs cover setup
- TypeScript / framework-specific scaffolding — out of scope for a dev-environment repo
