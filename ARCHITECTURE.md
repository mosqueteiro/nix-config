# Architecture

This document describes the structure and design of this NixOS/home-manager configuration repository, which uses the [den](https://den.oeiuwq.com/) framework (no-flake template).

## System Overview

| Property | Value |
|----------|-------|
| Machine | Framework Desktop (AMD Ryzen AI Max+ 395, 32-core) |
| GPU | AMD Radeon 8060S (RDNA 3.5 / Strix Point / gfx1151) |
| RAM | 128 GB |
| Storage | Single NVMe, LUKS encrypted, btrfs (subvolumes: `@`, `@home`) |
| Boot | UEFI, systemd-boot, TPM2 passwordless unlock + FIDO2 YubiKey |
| Desktop | KDE Plasma 6 on Wayland (via SDDM) |
| Sound | PipeWire (ALSA + PulseAudio compat) |
| State Version | 25.11 |

---

## The Two-Layer Doctrine

Configuration is split along one axis: **who needs it**.

| Layer | Question it answers | Owner | Directory |
|-------|---------------------|-------|-----------|
| **Host baseline** | "What does *this machine* provide no matter who logs in?" | `den.aspects.frameworkDesktop` | `modules/hosts/framework-desktop/` |
| **Portable profile** | "What do I carry to *every machine* I use — NixOS or not?" | `den.aspects.mosqueteiro` | `modules/users/mosqueteiro/` |

**Tie-breaker test:**

> "If frameworkDesktop burned down and I rebuilt on Pop!_OS tomorrow, would I still want this?" → user layer.
> "Would root or a second user need this to make the machine usable?" → host layer.
> Both yes → both layers, and each copy has a stated reason.

A package appearing in both layers is not a duplicate — it is two answers. Same package ⇒ same store path, so the only cost is a profile link. Current justified cross-layer copies: `brave` (system: machine default browser + any user; user: portable browser), `nixfmt`, `git`, `jq`, `sqlite` (system baseline + portable dev environment), `btop` (system `btop-rocm` for GPU monitoring; user plain + settings).

### Placement rules

| Kind of thing | Aspect | Scope |
|---|---|---|
| TTY/root rescue tools, baseline build tools | `common-cli` | system |
| GUI apps for any user of the machine | `desktop-apps` | system |
| Hardware enablement, system services, machine defaults | `frameworkDesktop` + host aspects | system |
| Machine capabilities (gaming, GPU compute, local AI services) | host aspects | system |
| Shell, prompt, dotfiles, fonts, editors | `mosqueteiro` | home-manager |
| Personal apps, dev toolchains, AI agents | `mosqueteiro.provides.*` | home-manager |

### Naming conventions

- **User-scoped aspects** are sub-aspects under the user aspect: `den.aspects.mosqueteiro.provides.<topic>` (e.g. `.apps`, `.dev-tools`, `.ai-agents`, `.wezterm`). This is structural namespacing: `meta.aspect-chain` records the origin and collisions with other users are impossible by construction.
- **Host aspects** use flat names and live in `modules/hosts/<name>/`. Do **not** use `provides` nesting on host aspects — nested keys under a host aspect are the host-user candidate slots (`den.aspects.<host>.<user>` is how den resolves a user on that host).
- **Layer-agnostic aspects** (used by both) live in `modules/common/` with flat names.

### Collision semantics (why conventions matter)

Aspect names are global. Two files defining the same aspect name **merge silently** (lists concatenate, class modules both apply) — only conflicting scalar options error. Guard after any move or rename:

```bash
grep -rhoE 'den\.aspects\.[A-Za-z0-9_.-]+ *=' modules --include='*.nix' | sed -E 's/ *=$//' | sort | uniq -d
```

Empty output = every aspect is defined exactly once.

Diamond includes (the same aspect reached via multiple paths, e.g. `allow-unfree`) are deduplicated by den's pipeline — including an aspect twice is safe.

---

## Directory Structure

```
.
|-- default.nix                         # Entry point
|-- AGENTS.md                           # Agent/AI assistant guidelines
|-- ARCHITECTURE.md                     # This document
|-- PLANS.md                            # Development plans & checklist
|-- README.md                           # Project overview & quick start
|-- nix-system.allium                   # Allium architectural spec (documentation)
|-- LICENSE                             # Unlicense (public domain)
|-- modules/
|   |-- den.nix                         # Fleet manifest: host/user declarations, schema defaults
|   |-- common/
|   |   |-- common.nix                  # Layer-agnostic aspects: allow-unfree, locale-denver,
|   |   |                               #   stable-nixpkgs, local-pkgs (overlays), common-cli
|   |-- hosts/
|   |   |-- framework-desktop/
|   |       |-- default.nix             # frameworkDesktop aspect: boot, LUKS/TPM2/FIDO2, networking,
|   |       |                           #   nix settings, nh, nix-ld, direnv, stateVersion
|   |       |-- desktop.nix             # desktop (PipeWire, Bluetooth), desktop-apps, virtualisation
|   |       |-- plasma6.nix             # plasma6-desktop (X11/SDDM/Plasma6, logind)
|   |       |-- gaming.nix              # gaming (Steam, Gamescope)
|   |       |-- amd-gpu.nix             # amd-gpu, strix-halo-gpu aspects
|   |       |-- ai-services.nix         # nix-amd-ai, lemonade, ollama, modular-ai aspects
|   |       |-- README.md               # Machine-specific hardware and unlock docs
|   |       |-- _hardware/
|   |           |-- hardware-configuration.nix # Auto-generated hardware scan (do not edit)
|   |-- users/
|       |-- mosqueteiro/
|           |-- profile.nix             # mosqueteiro aspect: shell, git, starship, fzf, zoxide, btop
|           |-- apps.nix                # mosqueteiro.provides.apps (personal GUI apps)
|           |-- dev-tools.nix           # mosqueteiro.provides.dev-tools, .ai-agents
|           |-- starship.toml           # Starship prompt theme
|           |-- wezterm/
|               |-- wezterm.nix         # mosqueteiro.provides.wezterm
|               |-- config/*.lua        # Wezterm configuration
|-- npins/
|   |-- default.nix                     # Fetcher library (auto-generated)
|   |-- sources.json                    # Pinned dependency manifest
|-- pkgs/
    |-- mojo/
    |   |-- default.nix                 # Source-built Mojo compiler (currently unused)
    |   |-- ...                         #   patch, README, NOTICE, LICENSE
    |-- mojo-max/
        |-- default.nix                 # Official stable GPU/MAX SDK package (pkgs.mojo)
        |-- sources.json                # Pinned Modular wheel sources and hashes
        |-- README.md                   # GPU/MAX package and upgrade guide
```

`modules/` is auto-imported by `import-tree`, which loads every `.nix` file except those under `/_`-prefixed directories (hence `_hardware/` for the explicitly-imported generated module). `default.nix` inside a directory has no special meaning to import-tree — it is just another module file, used by convention as a directory's primary file.

---

## Data Flow

```
npins/sources.json
  |
  v
npins/default.nix          # Fetcher: converts sources.json to Nix expressions
  |
  v
default.nix                # Entry point
  |-- imports npins
  |-- imports with-inputs          # Flake-like input wiring (no flake.nix)
  |-- calls with-inputs with input-follow overrides
  |-- feeds inputs into evalModules
  |-- imports modules/ via import-tree
  |
  v
modules/                   # Auto-imported by import-tree
  |-- den.nix              # Fleet manifest: declares hosts and users
  |-- common/              # Layer-agnostic aspect definitions
  |-- hosts/framework-desktop/  # Host-baseline aspect definitions
  |-- users/mosqueteiro/   # Portable-profile aspect definitions
       |
       |-- den.nix imports den.flakeModule
       |-- declares: host = frameworkDesktop, user = mosqueteiro
       |-- aspects compose via includes
       |
       v
den                         # Evaluates aspects contextually:
  |-- nixos blocks  -> nixosConfigurations.frameworkDesktop
  |-- homeManager blocks -> homeConfigurations.mosqueteiro
  |                        (also integrated into the NixOS host via the
  |                         home-manager NixOS module)
  v
.config.flake              # Final output, consumed by nixos-rebuild
```

### How the no-flake pattern works

1. **Pinning**: `npins/sources.json` pins all external dependencies (nixpkgs, den, home-manager, etc.) with exact revisions and hashes.
2. **Fetchers**: `npins/default.nix` converts `sources.json` into importable Nix expressions.
3. **Input wiring**: `default.nix` uses the `with-inputs` tool to collect all npins sources into an `inputs` attrset (simulating flake inputs), then calls `evalModules` with `import-tree` to recursively import `modules/`.
4. **Module evaluation**: `import-tree` imports the normal `.nix` modules under `modules/`. These modules import the den flake module, declare the host and user, and define or extend aspects. Underscore-prefixed directories such as `_hardware` are kept for explicitly imported host modules.
5. **Contextual dispatch**: den evaluates `nixos` attributes for the host context and `homeManager` attributes for the user context. Functions can conditionally apply config based on available context (e.g., `{ host, user, ... }`).
6. **Output**: The final configuration is exposed as `config.flake`, consumed by `nixos-rebuild --file . -A nixosConfigurations.frameworkDesktop`.

### The portable-profile deploy path

The user aspect tree never includes host aspects, so `homeConfigurations.mosqueteiro` evaluates without a NixOS host. On a non-NixOS machine (e.g. Pop!_OS or Debian with the nix package manager), install nix and activate that home configuration from this repo — host aspects never enter the picture. Keep the user tree host-agnostic: no ROCm-flavored packages (plain `btop`, not `btop-rocm`), no host-aspect includes.

---

## The den Framework

[den](https://den.oeiuwq.com/) is a Nix framework that consolidates configuration across Nix classes (NixOS, home-manager, darwin) using **aspects**.

### Aspects

Aspects group related configuration into composable units:

```nix
den.aspects.myFeature = {
  nixos = { pkgs, ... }: {
    # NixOS system-level config
  };
  homeManager = { pkgs, ... }: {
    # home-manager user-level config
  };
};
```

### Context-Driven Dispatch

Functions declare which context variables they need, and den evaluates them only when that context exists:

- `{ nixos.foo = 1; }` — runs everywhere
- `({ host, ... }: { ... })` — runs only when a host exists
- `({ host, user, ... }: { ... })` — runs only when both exist

### Includes and Provides

Aspects form a DAG through `includes`. Sub-aspects are created under `<parent>.provides.<name>` — this repo uses that for user-scoped aspects (`mosqueteiro.provides.apps`). Children are not auto-included; list them in the parent's `includes` explicitly.

**Important**: since den v0.20.0 (#694), a *user* aspect's `nixos` content no longer reaches the host. User aspects in this repo are home-manager only.

---

## Aspects Defined

### Fleet manifest — `modules/den.nix`

No aspect bodies. Declares:

- `den.hosts.x86_64-linux.frameworkDesktop.users.mosqueteiro` — the fleet: which hosts exist and who is on them
- `den.schema.user.classes = [ "homeManager" ]` — default class for host users
- `den.default.homeManager.home.stateVersion = "25.11"` — default HM state version

### Common — `modules/common/common.nix`

- **`allow-unfree`** (NixOS + HM) — `nixpkgs.config.allowUnfree = true` in both scopes
- **`locale-denver`** (NixOS) — America/Denver timezone, en_US.UTF-8 locale settings
- **`stable-nixpkgs`** (HM) — overlays `pkgs.stable` from the pinned `nixos-25.11` channel
- **`local-pkgs`** (NixOS + HM) — overlay providing `pkgs.allium-tools` (upstream flake), `pkgs.mojo` (official GPU/MAX SDK from `pkgs/mojo-max`), `pkgs.mojo-source` (source-built compiler from `pkgs/mojo`, currently unused), and a Discord override patching `build_info.json` for the new module loader (drop when the nixpkgs pin moves past nixpkgs#596428)
- **`common-cli`** (NixOS) — TTY/root baseline: fastfetch, jq, vim, unzip, wget, nixfmt, npins, git, gcc, gnumake, sqlite; sets system `EDITOR=vim`

### Host baseline — `modules/hosts/framework-desktop/`

- **`frameworkDesktop`** (`default.nix`) — the main host aspect:
  - Imports `_hardware/hardware-configuration.nix` + `nixos-hardware` Framework AMD AI Max 300 module
  - Boot: systemd-boot, TPM2 + FIDO2 initrd unlock
  - zramSwap, fwupd, NetworkManager
  - Nix: flakes + nix-command, `nix-amd-ai.cachix.org` substituter, auto-optimise-store
  - nh with auto-clean (14d/7 generations), nix-ld, direnv + nix-direnv
  - `btop-rocm` system package; `system.stateVersion = "25.11"`
- **`desktop`** (`desktop.nix`) — PipeWire (ALSA/Pulse, 32-bit), rtkit, Bluetooth; includes `common-cli` and `desktop-apps`
- **`desktop-apps`** (`desktop.nix`) — Firefox (module), Brave (system package + default-browser mime), Qalculate! Qt; includes `allow-unfree`
- **`virtualisation`** (`desktop.nix`) — Podman with DNS-enabled default network
- **`plasma6-desktop`** (`plasma6.nix`) — X11 base, SDDM (Numlock on), Plasma 6, logind power-key handling
- **`gaming`** (`gaming.nix`) — Steam, Gamescope
- **`amd-gpu`** (`amd-gpu.nix`) — AMD graphics with 32-bit compat, OpenCL, ROCm ICD, rocminfo/rocm-smi
- **`strix-halo-gpu`** (`amd-gpu.nix`) — `HSA_OVERRIDE_GFX_VERSION=11.5.1` / `HCC_AMDGPU_TARGET=gfx1151`, mirrored into HM session env; includes `amd-gpu`
- **`nix-amd-ai`** (`ai-services.nix`) — AMD NPU module (NPU/Vulkan/ROCm), GTT pool sizing, user in video/render groups
- **`lemonade`** (`ai-services.nix`) — enables Lemonade on the NPU; includes `nix-amd-ai`
- **`ollama`** (`ai-services.nix`) — ollama-rocm service with `gemma4:e4b`, Open WebUI; includes `strix-halo-gpu`. *Defined but currently not included by the host.*
- **`modular-ai`** (`ai-services.nix`) — pixi + nix-ld libraries for precompiled Pixi environments; includes `strix-halo-gpu`

### Portable profile — `modules/users/mosqueteiro/`

- **`mosqueteiro`** (`profile.nix`) — the user aspect:
  - Includes: `define-user`, `primary-user`, `user-shell "zsh"`, `allow-unfree`, and its own `provides` children (`apps`, `dev-tools`, `ai-agents`, `wezterm`)
  - zsh (vi mode, autosuggestions, syntax highlighting; `den-build`/`den-test`/`den-suwitch`/`cd=z` aliases), starship, fzf, zoxide, btop (plain package + settings), git identity
  - `EDITOR=nvim`, nerd font, pandoc, poppler-utils, qpdf
- **`mosqueteiro.provides.apps`** (`apps.nix`) — personal GUI apps: Brave, Bitwarden, Signal, Discord (the last two via the `local-pkgs` Discord override)
- **`mosqueteiro.provides.dev-tools`** (`dev-tools.nix`) — the portable toolchain: stable neovim (the editor), ripgrep, fd, jq, yq, tree, tlrc, ghostscript, tectonic, imagemagick, mermaid-cli, sqlite, gh, go, nodejs_24, python314, nil, nixd, nixfmt, devenv, allium-tools, mojo; includes `stable-nixpkgs` and `local-pkgs` (overlays reach the HM scope through this include)
- **`mosqueteiro.provides.ai-agents`** (`dev-tools.nix`) — AI agent tooling: opencode (antigravity-cli/hub land here next)
- **`mosqueteiro.provides.wezterm`** (`wezterm/`) — terminal + Lua config, `wezterm-dev` alias

---

## Aspect Inclusion DAG

```
frameworkDesktop
  |-- den.provides.hostname
  |-- den.aspects.locale-denver
  |-- den.aspects.allow-unfree
  |-- den.aspects.desktop
  |   |-- den.aspects.common-cli
  |   |-- den.aspects.desktop-apps
  |       |-- den.aspects.allow-unfree
  |-- den.aspects.plasma6-desktop
  |-- den.aspects.gaming
  |-- den.aspects.common-cli          (redundant with desktop's include; explicit)
  |-- den.aspects.modular-ai
  |   |-- den.aspects.strix-halo-gpu
  |       |-- den.aspects.amd-gpu
  |-- den.aspects.lemonade
  |   |-- den.aspects.nix-amd-ai
  |-- den.aspects.virtualisation

mosqueteiro
  |-- den.provides.define-user
  |-- den.provides.primary-user
  |-- den.provides.user-shell "zsh"
  |-- den.aspects.allow-unfree
  |-- den.aspects.mosqueteiro.provides.apps
  |   |-- den.aspects.allow-unfree
  |-- den.aspects.mosqueteiro.provides.dev-tools
  |   |-- den.aspects.stable-nixpkgs
  |   |-- den.aspects.local-pkgs
  |-- den.aspects.mosqueteiro.provides.ai-agents
  |-- den.aspects.mosqueteiro.provides.wezterm

(defined, not included: den.aspects.ollama)
```

---

## Pinned Dependencies

All external dependencies are pinned via `npins/sources.json`:

| Pin | Source | Purpose |
|-----|--------|---------|
| `nixpkgs` | nixpkgs-unstable channel (27.05pre snapshot `478c8314389e`) | Main package source |
| `nixpkgs-stable` | nixos-25.11 | Stable overlay (`pkgs.stable`) |
| `den` | `vic/den` | den framework |
| `import-tree` | `vic/import-tree` | Auto-imports modules/ tree |
| `with-inputs` | `vic/with-inputs` | Flake-like inputs without flakes |
| `home-manager` | `nix-community/home-manager` | User-level config |
| `nixos-hardware` | `NixOS/nixos-hardware` | Framework Desktop hardware module |
| `flake-aspects` | `vic/flake-aspects` | den's aspect system library |
| `allium-tools` | `juxt/allium-tools` | allium CLI + LSP |
| `nix-amd-ai` | `noamsto/nix-amd-ai` | AMD NPU/AI (lemonade) support |
| `nix-amd-ai-flake-parts` | (follows) | Transitive dep resolution |
| `nix-amd-ai-nix-darwin` | (follows) | Transitive dep resolution |
| `nix-amd-ai-nixpkgs-lib` | (follows) | Transitive dep resolution |

The three "follows" pins exist solely to resolve `nix-amd-ai`'s transitive dependencies to single pinned versions.

To update these pins, see [`docs/UPGRADE.md`](docs/UPGRADE.md) — including **Pin Version Tracking**, which records each pin's current snapshot and the latest investigation of what an update would bring.

---

## Key Files

| File | Purpose |
|------|---------|
| `default.nix` | Entry point — wires npins, with-inputs, import-tree |
| `modules/den.nix` | Fleet manifest — host/user declarations + schema defaults |
| `modules/common/common.nix` | Layer-agnostic aspects (unfree, locale, overlays, common-cli) |
| `modules/hosts/framework-desktop/default.nix` | Host aspect — hardware, boot, system services |
| `modules/hosts/framework-desktop/README.md` | Framework Desktop hardware and unlock documentation |
| `modules/hosts/framework-desktop/_hardware/hardware-configuration.nix` | Auto-generated hardware scan (do not edit) |
| `modules/users/mosqueteiro/` | Portable user profile (profile, apps, dev-tools, wezterm) |
| `npins/sources.json` | Pinned dependency manifest (do not edit manually) |
| `nix-system.allium` | Allium specification — domain-level architectural description |
| `pkgs/mojo/default.nix` | Source-built Mojo package definition (currently unused) |
| `pkgs/mojo-max/default.nix` | Official stable GPU/MAX SDK package definition |

### Host-specific hardware module

The generated hardware module lives at `modules/hosts/framework-desktop/_hardware/hardware-configuration.nix` and is explicitly imported by the `frameworkDesktop` aspect. It contains filesystem, initrd, kernel-module, and platform-detection settings generated by `nixos-generate-config` and should not be edited manually.

---

## Build & Apply

```bash
# Validate configuration (build without switching)
nixos-rebuild build --file . -A nixosConfigurations.frameworkDesktop

# Apply configuration to running system (requires sudo)
sudo nixos-rebuild switch --file . -A nixosConfigurations.frameworkDesktop

# Evaluate config (type check)
nix eval --file . nixosConfigurations.frameworkDesktop.config.system.build.toplevel
```

Shell aliases (in zsh):
- `den-build` → `nixos-rebuild build ...`
- `den-test` → `sudo nixos-rebuild test ...`
- `den-suwitch` → `sudo nixos-rebuild switch ...`

---

## Debugging

- **Type checking**: `nix eval --file . nixosConfigurations.frameworkDesktop.config.networking.hostName`
- **Trace context**: Add `builtins.trace` to see available context variables
- **REPL**: `nix repl` for interactive exploration
- **Formatting**: `nixfmt $(find modules -name '*.nix' ! -path '*_hardware*')`, `nil diagnostics` for linting

See the [den debug guide](https://den.oeiuwq.com/guides/debug/) for more.
