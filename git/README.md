# git/

Two config files and a section-long walkthrough of the one feature most dotfiles repos skip: **SSH commit signing**, end-to-end, including the GitHub setup step everyone misses on the first try.

## What's here

| File | What it does |
|------|--------------|
| `gitconfig` | Aliases, signing config, delta pager, sensible defaults. Symlinks to `~/.gitconfig`. |
| `gitignore_global` | Global ignore patterns — OS junk, editor files, language build output. Sourced via `core.excludesfile` in `gitconfig`. |

## Why this section leads with commit signing

Open any GitHub profile. The commits with a green **Verified** badge next to them came from a developer who set up commit signing. The ones without didn't. It's not a security feature most solo developers actually need — it's a craft signal. A small one, but the kind that compounds.

GPG signing was the original way. It works, but the keyring management is a pain — a separate trust web from your SSH keys, dependent on `gpg-agent`, prone to "Inappropriate ioctl for device" errors in non-interactive shells. Since git 2.34 (released November 2021), there's a better option: **SSH signing**. You already have an SSH key for pushing to GitHub. Now it can sign commits too.

This is what the `gitconfig` here is set up for. The walkthrough below is the end-to-end.

---

## SSH commit signing — full walkthrough

This walkthrough assumes you can already push to GitHub via SSH (your `git push` already works without a password prompt). If not, do [GitHub's SSH key setup](https://docs.github.com/en/authentication/connecting-to-github-with-ssh/generating-a-new-ssh-key-and-adding-it-to-the-ssh-agent) first, then come back.

### Step 1 — Verify your git version

```bash
git --version
```

You need **git 2.34 or newer** for SSH signing support. Most modern macOS (`brew install git`) and Linux installs have this. If you're below 2.34, upgrade git before continuing.

### Step 2 — Find your SSH key

```bash
ls ~/.ssh/
```

You're looking for an `id_ed25519` (modern, recommended) or `id_rsa` (older) pair — the `.pub` file is your public key, the one without an extension is your private key. The walkthrough below assumes `id_ed25519`. If yours is `id_rsa`, substitute accordingly.

If you don't see either, you haven't set up SSH for GitHub yet — go do that, then resume here.

### Step 3 — Create `~/.ssh/allowed_signers`

This file tells git *which* SSH keys are allowed to sign commits, and which identity (email) each key represents. Without it, you can sign commits but `git log --show-signature` won't verify them locally.

One-liner to generate it from your existing key:

```bash
echo "$(git config user.email) $(cat ~/.ssh/id_ed25519.pub)" >> ~/.ssh/allowed_signers
```

Verify:

```bash
cat ~/.ssh/allowed_signers
```

You should see one line: `your.email@example.com ssh-ed25519 AAAAC3NzaC1l...`

If you set `user.email` per-repo and not globally, replace `$(git config user.email)` with your literal email.

### Step 4 — Set up gitconfig

If you're using this repo's `gitconfig`, the relevant lines are already in there:

```ini
[commit]
    gpgSign = true

[gpg]
    format = ssh

[gpg "ssh"]
    allowedSignersFile = ~/.ssh/allowed_signers
```

You also need to tell git *which* SSH key to sign with. This is the line you add per-machine (not per-repo, and not in the shared gitconfig — it's machine-local):

```bash
git config --global user.signingkey ~/.ssh/id_ed25519.pub
```

Note: it's the **public** key (the `.pub` file). Git uses it to identify the signature; the matching private key does the actual signing via your SSH agent.

### Step 5 — The step everyone misses: add the key to GitHub *as a signing key*

This is the one. People set up everything above, push a commit, see no Verified badge, and spend an hour wondering why.

In GitHub's UI, your SSH key for *authentication* (pushing) and your SSH key for *signing* (verifying commits) are **two separate entries**, even when it's literally the same key.

1. Go to [GitHub → Settings → SSH and GPG keys](https://github.com/settings/keys).
2. You probably see your key listed under **Authentication keys**. That's the one that lets you push.
3. Click **New SSH key**.
4. Title: anything (e.g., "Signing key — my-laptop").
5. **Key type dropdown: change it from "Authentication Key" to "Signing Key".** This is the part that gets missed.
6. Paste the same public key contents (`cat ~/.ssh/id_ed25519.pub`).
7. Add SSH key.

Now the same physical key is registered twice: once as an auth key, once as a signing key. GitHub treats them as independent — and it'll only show **Verified** on commits if the signing entry exists.

### Step 6 — Test it

Make a commit. Doesn't matter where, doesn't have to be a real change:

```bash
cd /tmp
mkdir signing-test && cd signing-test
git init
git commit --allow-empty -m "Test signed commit"
git log --show-signature
```

You should see:

```
Good "git" signature for your.email@example.com with ED25519 key SHA256:...
```

If you get that locally, the local setup is correct. Now push to a real repo (any one of yours) and check GitHub — the commit should show **Verified** in the UI.

### Step 7 — Troubleshooting

**"error: gpg failed to sign the data"**
Your SSH agent might not have the key loaded. Run `ssh-add ~/.ssh/id_ed25519` (it'll prompt for the key passphrase if there is one). On macOS, `ssh-add --apple-use-keychain ~/.ssh/id_ed25519` loads it persistently from Keychain.

**Local `git log --show-signature` says "No signature" on a commit you just made**
Check that `commit.gpgSign = true` is actually being read: `git config --get commit.gpgSign` should return `true`. If it returns nothing, the gitconfig isn't being picked up — verify the symlink with `ls -la ~/.gitconfig`.

**Local says "Good signature" but GitHub doesn't show Verified**
You skipped Step 5. The key isn't registered as a Signing Key on GitHub. Same key, different dropdown selection — go re-add it as a signing key.

**`git log --show-signature` shows "No principal matched"**
Your `~/.ssh/allowed_signers` file doesn't have an entry matching your commit's email. Re-run the one-liner in Step 3 with the correct email.

---

## gitconfig — what's set and why

### The defaults that earn their keep

`init.defaultBranch = main` — silences git's "hint: Using 'master' as the name for the initial branch" message on every `git init`, and matches GitHub's default.

`core.editor = code -w` — opens commit messages in VS Code, waits for the window to close. Change to `nvim`, `emacs`, etc. if you prefer.

`core.pager = delta` — pipes `git log`, `git diff`, `git show` through [delta](https://github.com/dandavison/delta), a syntax-highlighted side-by-side diff viewer. Drop-in replacement for less; the config also tells git to fall back to less if delta isn't installed. Delta's own config (line numbers, theme) lives in the `cli-tools/` section.

`core.excludesfile = ~/.gitignore_global` — tells git to honor the global ignore (see the gitignore section below).

`push.autoSetupRemote = true` — first `git push` of a new branch automatically sets the upstream tracking. Saves typing `git push -u origin <branch>` constantly. Low-controversy: turning this on doesn't change behavior for existing branches.

### The one that's commented out: `pull.rebase`

The `gitconfig` ships with `[pull] rebase = true` commented out — opinionated enough that I want you to opt in rather than inherit a default that changes your mental model.

**Pro:** keeps history linear. When you `git pull` and your local has commits the upstream doesn't, rebase replays your commits on top of upstream instead of creating a merge commit. The log stays readable; no "Merge branch 'main' into 'main'" cluttering things.

**Con:** if you're used to merge-pulls, rebase can feel disorienting. Your local commits' SHAs change (because they're being recreated on a new base). If you'd pushed those commits to a shared branch, rebasing rewrites history that others might've already pulled — bad.

If you only ever pull on branches you own (the common solo-developer case), turn it on. If you collaborate on shared branches you sometimes pull on without finishing first, leave it off and pass `--rebase` to specific pulls.

### Aliases — five that earn their keep

```bash
git s        # status, shorter
git lg       # graph view, all branches, one line per commit
git ll       # recent commits with relative dates, colored
git amend    # add staged changes to the last commit, keep the message
git undo     # undo last commit, keep changes staged
```

`git lg` is the one to learn first. Running it on a multi-branch repo makes the branch topology instantly visible — far more useful than scrolling through `git log`.

![git log graph view of this repo, one line per commit, showing the section-by-section build history](../assets/git/git-log-graph.png)

`git amend` is the one to use carefully. It rewrites the last commit. Don't use it on commits you've already pushed to a shared branch (force-push to fix it is possible but messy).

`git undo` is the safety net. Made a commit, realized you wanted to keep iterating? `git undo` puts you back to "staged changes, no commit yet" — nothing is destroyed.

---

## gitignore_global — philosophy and what's in it

### Scope: what belongs here vs. in a per-project `.gitignore`

**Global** = things every developer wants ignored regardless of project. OS metadata (`.DS_Store`, `Thumbs.db`), editor swap files (Vim `.swp`, Emacs `~`), language build artifacts that show up everywhere you use that language (`__pycache__/`, `node_modules/`, `target/`).

**Per-project** = things specific to *this* project's structure. A Django project's `/staticfiles/`, a Flutter project's `/build/ios/`, this-project's database dump filenames. Those belong in the project's own `.gitignore`, committed alongside the code.

The test: **"If I delete this project tomorrow and start a new one in a different language, do I still want this pattern ignored?"** If yes → global. If no → project-level.

### What's in here

Sections cover: macOS, Windows, Linux, common editors (VS Code, JetBrains, Sublime, Vim, Emacs, Xcode), languages (Python, Node, Ruby, Java, Rust, Go, C/C++), databases, logs, environment files (with secret-protection emphasis), build output, archives, certificates, and personal scratch files.

### A few opinionated calls worth knowing about

**`.env*` ignored, `.env.example` and `.env.sample` allowed.** The `!.env.example` allow-list pattern is the standard convention for shipping a template file (with placeholder values) while never tracking the real one. Honor it in your project structure — readers expect it.

**`Cargo.lock` is NOT ignored globally.** Modern Rust guidance: commit it for binaries (reproducible builds), ignore it for libraries (let consumers resolve their own versions). Too project-specific for a global rule.

**Package-manager lock files (`package-lock.json`, `yarn.lock`, `pnpm-lock.yaml`, `Pipfile.lock`, `poetry.lock`, `composer.lock`) ship commented-out.** The default is "commit lock files for reproducible builds" — uncomment only if you have a specific reason (library you want consumers to resolve fresh).

**Personal scratch patterns** (`TODO`, `NOTES`, `notes.txt`, `scratch.*`) are included. The convention: when you want to think out loud in a project directory without committing the thinking, `touch TODO` and start writing. Won't show up in `git status`. Adopt or remove these to match your habits.

**Vim swap file patterns** look like noise (`[._]*.s[a-v][a-z]`, etc.) but they're correct — Vim creates swap files with predictable letter patterns and the soup catches them all. Defensive, harmless, worth keeping.

---

## GitHub CLI (`gh`)

Optional but worth installing. `gh` lets you create repos, manage PRs, edit visibility, and view runs from your terminal without browser tab-switching.

### Install

```bash
# macOS
brew install gh

# Ubuntu / Debian
sudo apt install gh

# Other Linux distros
# See https://github.com/cli/cli#installation
```

### Authenticate

```bash
gh auth login
```

This walks you through:

1. **Which GitHub** — github.com (vs Enterprise).
2. **Preferred protocol** — pick SSH (matches the rest of this setup).
3. **Upload SSH key** — `gh` can register your existing key with GitHub if it's not already there. If you set up SSH signing earlier, your key is already known; skip.
4. **How to authenticate** — pick "Login with a web browser." Easier than the token flow, no copy-pasting tokens around.
5. **Scopes** — see below.

### Understanding scopes

Each scope you grant lets `gh` (and anything that uses your `gh` auth token) do specific things on your account. The default `gh auth login` flow asks for a sensible starter set, but it's worth knowing what each one unlocks before you click Authorize:

| Scope | What it lets `gh` do | Be deliberate because... |
|-------|---------------------|---|
| `repo` | Read/write all your repos (public and private), incl. issues, PRs, releases | This is broad. It's the price of `gh` being useful at all. |
| `read:org` | Read membership of orgs you're in | Needed for `gh pr` to work in org repos. Read-only, low risk. |
| `gist` | Create/edit your gists | Needed for `gh gist create`. Skip if you don't use gists. |
| `delete_repo` | Delete repos you own | `gh repo delete <name> --yes` becomes a silent, no-prompt destructive operation. |
| `workflow` | Update GitHub Actions workflow files via push | Needed if you push commits that modify `.github/workflows/`. |

`delete_repo` deserves a specific call-out. Once granted, `gh repo delete asifulshiam/my-repo --yes` will delete the repo with no confirmation prompt. That's powerful and reversible only within GitHub's 90-day account-deletion grace period (which doesn't apply to individual repo deletions). Grant it deliberately, knowing the cost.

### Reversibility — how to revoke later

The OAuth grant for `gh` persists on your GitHub account until you revoke it. To see what's authorized and revoke if needed:

→ https://github.com/settings/applications

Find "GitHub CLI" in the **Authorized OAuth Apps** list. From there you can revoke entirely (forces `gh auth login` again next time) or, if `gh` supports it for that scope, narrow the scopes without revoking.

To add a scope without re-doing the whole auth flow:

```bash
gh auth refresh -s delete_repo    # example: adding delete_repo later
```

### What `gh` is good for

The commands worth learning:

```bash
gh repo create my-project --public --license mit
gh repo edit --visibility public --accept-visibility-change-consequences
gh repo list <username> --limit 30 --json name,visibility
gh pr create --fill                   # PR from current branch with auto-filled title/body
gh pr view --web                      # open the current branch's PR in browser
gh issue create --title "..." --body "..."
gh run list                           # GitHub Actions runs for current repo
gh run view <id> --log                # logs for a specific run
```

The full reference is `gh --help` and `gh <command> --help`. The `--help` habit pays off — `gh`'s flag names occasionally drift between versions, and `--help` shows what's actually available on your install.

---

## What's not here

- **Conditional includes** (`[includeIf "gitdir:~/work/"]`) for per-directory work/personal email split — useful if you have it, but adding it as a default would be presumptuous.
- **GPG signing config** — superseded by SSH signing as the simpler default. If you have an existing GPG setup, the [official docs](https://docs.github.com/en/authentication/managing-commit-signature-verification) cover the gitconfig side.
- **Hook scripts** (`.git/hooks/pre-commit`, etc.) — git hooks are per-repo, not global. For project-wide hook management, [pre-commit](https://pre-commit.com/) is the right tool, configured per-project.

If you want any of these, the configs here don't get in your way — add them on top.
