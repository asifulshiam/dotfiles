# vms/ — Running a Linux VM to test these dotfiles

> **TL;DR:** This section exists so you can **test the Linux-side of this repo without owning a Linux machine**. Run a Linux distro in a VM, clone this repo inside it, apply the configs, and verify the apt-packages list and shell setup actually work on a real Linux. **Skip this section if** you already have a Linux box (physical or cloud) or never plan to use Linux. **Stay if** you're on macOS and want to validate that what's in this repo isn't subtly broken on the other half of the supported platforms.

No config files ship here — VMs aren't dotfiles. This README explains *which* VM tool to pick for your host OS, *which* Linux guest to run, *the two footguns* that catch first-time Apple Silicon VM users, and *how to apply this repo* once the VM is up.

---

## Why bother running a Linux VM at all

If you only use macOS, every config file in this repo could subtly assume macOS behavior — Homebrew paths, Apple Silicon binaries, `pbcopy`/`pbpaste` instead of `xclip`, `open` instead of `xdg-open`. A Linux VM is the cheapest way to keep yourself honest:

- The `packages/apt-packages.txt` only stays accurate if someone occasionally tests it
- The `shell/zshrc` cross-platform sections only stay working if they get exercised on Linux
- "Tested on" claims in the main README are only true if there's a Linux machine somewhere where you can re-verify

A VM is the lightweight version of "I have a Linux box for testing." Spin up, test, shut down, no second hardware needed.

---

## Pick the right VM tool for your host

The right pick depends on both your host OS and what you plan to run inside the VM. Both UTM and VMware Fusion are now free for personal use on macOS, so cost isn't the deciding factor.

| Host OS | Linux guests | Windows guests (with 3D / DirectX) | macOS guests |
|---------|--------------|------------------------------------|--------------|
| **macOS (Apple Silicon)** | **UTM** — free, ARM-native, fast Linux on Virtualize mode. The default for Linux work. | **VMware Fusion** — DirectX 11 + 3D acceleration on Windows 11 ARM since Fusion 13.5. UTM has no GPU acceleration for Windows guests. | UTM (macOS guest support on Apple Silicon is limited to macOS 12+ on M1+, ARM-only) |
| **macOS (Intel)** | Either UTM or VMware Fusion — both work | VMware Fusion (broader Windows version support, including x86 Windows) | VMware Fusion |
| **Linux** | **VirtualBox** — free, well-maintained, works on x86 Linux. KVM/QEMU directly is more powerful but has a steeper setup curve. | VirtualBox (limited DirectX support) | Not officially supported anywhere — macOS guests are an Apple-host-only thing |
| **Windows** | Not covered here | n/a (you'd just run Windows natively) | Not supported |

**Architecture note for Apple Silicon:** Both UTM (Virtualize mode) and VMware Fusion on M-series Macs are **ARM-only for guests**. Neither can run x86 OSes natively — UTM offers x86 emulation (slow, fine for occasional testing); VMware Fusion doesn't support x86 guests at all on Apple Silicon. If you need to test on real x86 Linux or x86 Windows, the realistic path is **separate x86 hardware** (an old laptop, a dedicated test PC) — virtualizing x86 on ARM is too slow for serious work.

**Not recommended for this purpose:** Parallels (paid subscription, no clear advantage over UTM + Fusion combination for most workflows), Hyper-V (Windows-host only and outside this repo's scope), Docker (containers are not VMs — they share the host kernel, so they don't catch the same class of cross-platform issues).

---

## Quick-start: UTM + a Debian/Ubuntu-family Linux on macOS

This is the 80% case — most readers of this repo are on macOS, and the `apt-packages.txt` shipped in this repo targets the Debian/Ubuntu apt ecosystem. So the easiest path to "test this repo on Linux" is a guest from that family.

### Install UTM

```bash
brew install --cask utm
```

Or download from [mac.getutm.app](https://mac.getutm.app/).

### Get a Linux ISO — ARM build, not x86

On Apple Silicon Macs (M1/M2/M3/M4), you want an **ARM64 / aarch64** ISO. Running x86 ISOs via UTM's emulation is possible but very slow — sluggish enough that you'll stop using the VM, which defeats the purpose.

Distros with maintained ARM64 builds that work well for testing this repo:

- **Ubuntu Server (ARM64):** https://ubuntu.com/download/server/arm — the lean choice, no desktop overhead, fits this repo's apt-targeted config testing
- **Ubuntu Desktop (ARM64):** https://ubuntu.com/download/desktop — same apt ecosystem with a GUI
- **Debian (ARM64):** https://www.debian.org/CD/netinst/ — minimal install, also apt-based
- **Fedora (ARM64):** https://fedoraproject.org/server/download/ — RPM-based, useful if you want to verify the repo's "we recommend apt but tools usually work elsewhere" claim
- **Arch Linux ARM:** https://archlinuxarm.org/ — for the rolling-release crowd; pacman not apt

For testing `packages/apt-packages.txt` specifically, stick with an apt-based distro (Ubuntu or Debian). The other distros are useful for verifying that the shell, git, and cli-tools configs (which don't depend on apt) work on other package ecosystems too.

### Create the VM

1. Open UTM → **Create a New Virtual Machine**
2. Choose **Virtualize** (not Emulate — Virtualize is the fast path on Apple Silicon)
3. Choose **Linux**
4. **Boot ISO Image** → point to the downloaded ARM64 ISO
5. **Memory:** 4 GB minimum, 8 GB if you have it to spare
6. **CPU Cores:** 2–4 (don't give the VM all your cores)
7. **Storage:** 20 GB is plenty for testing this repo; 40 GB if you want headroom
8. **Shared Directory:** optional — useful for moving files between host and guest
9. Save the VM, click ▶ to boot, install Linux normally inside the VM

After install, eject the ISO from the VM settings so it boots from disk on next start.

### Verify it works

Inside the VM:

```bash
uname -m            # should print: aarch64
cat /etc/os-release # confirm it's the distro and version you expect
```

---

## Quick-start: VirtualBox + Ubuntu on Linux

For readers on a Linux host who want a different distro for testing.

### Install VirtualBox

```bash
sudo apt install virtualbox        # Debian/Ubuntu
sudo dnf install VirtualBox        # Fedora
```

Or download from [virtualbox.org](https://www.virtualbox.org/wiki/Downloads).

### Create the VM

Standard VirtualBox flow — New → Linux → Ubuntu (64-bit) → 4 GB RAM, 20 GB disk, point at the ISO. On x86 Linux, use the x86_64 ISO (the standard "Ubuntu Desktop" download).

---

## Two footguns

### Footgun 1 — Apple Silicon needs ARM guests

This trips up almost everyone the first time. On an M-series Mac, the rules are the same in both UTM and VMware Fusion:

- ✅ **ARM64 ISO → UTM Virtualize mode (or VMware Fusion)** → fast, full-speed Linux. This is the only fast, correct combination on Apple Silicon.
- ⚠️ **x86_64 ISO → UTM Emulate mode** → works, but emulating x86 on ARM is *very* slow. Boot takes 5+ minutes, `apt install` takes 10x as long, you'll lose patience and stop using the VM. Use only for one-off compatibility checks, never daily work.
- ❌ **x86_64 ISO → UTM Virtualize mode** → won't boot. Architecture mismatch.
- ❌ **x86_64 ISO → VMware Fusion on Apple Silicon** → not supported at all. Fusion on M-series Macs is ARM-only for guests.

If a tutorial says "download the standard Ubuntu ISO" without specifying architecture, that's an Intel-era tutorial. On Apple Silicon, navigate to the ARM64 download page specifically.

**For genuine x86 testing**, the realistic path is separate x86 hardware (an old laptop, a dedicated test PC). Virtualizing x86 on ARM is fine for "does this boot at all" verification, but not for repeated testing of slow operations like package installs.

### Footgun 2 — Default networking blocks SSH from the host

Out of the box, UTM and VirtualBox both use **NAT / Shared Network**. The guest can reach the internet, but the host CANNOT reach the guest by IP. So `ssh user@<vm-ip>` from your Mac terminal into the running Linux VM fails — no route, no port reachable.

Two ways to fix it, depending on what you want:

**Option A — Port forward (simplest):**

In UTM: VM Settings → Network → Port Forwarding → Add rule: Host port `2222` → Guest port `22` (SSH).

Then from the macOS terminal:

```bash
ssh -p 2222 your-vm-user@localhost
```

In VirtualBox: VM Settings → Network → Advanced → Port Forwarding → same idea.

**Option B — Bridged networking (VM gets its own LAN IP):**

In UTM: VM Settings → Network → Network Mode → **Bridged**. The VM gets an IP on your local network, just like another machine. SSH directly to that IP.

In VirtualBox: VM Settings → Network → Attached to: **Bridged Adapter**.

Bridged is more "real" but exposes the VM to your LAN — fine on a home network, ask first on a corporate or shared network.

Port forwarding is good enough for testing this repo.

---

## Once the VM is running — applying this repo

Inside the Linux VM:

```bash
# Install the basics needed to clone the repo
sudo apt update
sudo apt install -y git curl

# Clone this repo into the VM
git clone https://github.com/<your-username>/dotfiles.git ~/dotfiles
cd ~/dotfiles

# Run the apt-packages list
sudo apt update
awk '/^[^#]/ && !/^$/ {sub(/[ \t]*#.*$/, ""); print}' packages/apt-packages.txt | xargs sudo apt install -y

# Symlink the shell files (or use your dotfile manager of choice)
ln -s ~/dotfiles/shell/zshrc ~/.zshrc
ln -s ~/dotfiles/shell/zshenv ~/.zshenv
# ...etc

# Switch shell to zsh if not already
chsh -s $(which zsh)

# Open a new terminal, verify things work
```

Note: the install steps above are the same as on a real Linux machine — the VM is just providing a clean Linux environment to run them in. If something breaks in the VM, the same thing would break on a fresh Linux box; fix it here, then commit the fix back to the repo.

---

## What's not here

- VM templates or pre-built disk images — too large for a git repo, age poorly, and locking you to a specific OS version defeats "test on a fresh install"
- Snapshot management workflows — UTM and VirtualBox both have GUI snapshot tools; use them, no special workflow needed
- Windows VMs — out of scope for a cross-platform-Linux-and-macOS dev environment repo
- Cloud VM setup (AWS, GCP, DigitalOcean) — different problem space; if you have a cloud VM, ssh in and clone the repo the same way as a local VM
- Kubernetes / container orchestration — containers aren't VMs and don't catch the same issues
