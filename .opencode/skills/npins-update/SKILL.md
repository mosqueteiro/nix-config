---
name: npins-update
description: Use when updating pinned dependencies, upgrading nixpkgs/den/home-manager, updating a package to a newer version (e.g. opencode), refreshing dependencies, investigating what an update would bring, or rolling back a failed update.
compatibility: opencode
metadata:
  audience: nix-config
  workflow: npins-dependency-management
---

# npins Update

The agent can only **build** (validate). Applying the config with `sudo nixos-rebuild switch` is outside the agent's capability — present the command for the user to run.

For the full walkthrough see [`docs/UPGRADE.md`](../../../docs/UPGRADE.md).

## Workflow (one pin at a time)

Always work on a **single pin** per cycle. Each pin (`nixpkgs`, `den`, `home-manager`, etc.) evolves independently; updating one at a time isolates breakage and keeps rollbacks simple.

### Step 1 — Investigate and review findings (before touching the pin)

Check the pin's **Pin Version Tracking** entry in [`docs/UPGRADE.md`](../../../docs/UPGRADE.md#pin-version-tracking):

- Run the drift report first — `bash <skill-dir>/scripts/pin-status.sh` — for a factual per-pin status (in sync / commits behind / channel tip). It answers "did we check X?" in one command.
- Read the latest investigation — it may already answer what the update would bring.
- If stale or missing, research what an update would bring **without changing the pin**:
  - Channel pins (`nixpkgs`, `nixpkgs-stable`): check [Repology](https://repology.org/) or [nixpkgs-multiverse](https://nixmultiverse.com/) for the packages we track (listed per pin in UPGRADE.md).
  - Git pins (`den`, `home-manager`, ...): check branch HEAD, release notes, changelog.
- **Overwrite** the pin's **Latest investigation** block with findings (keep the created date, set updated to today). Do this *before* updating so the decision is recorded either way.
- **Present the findings to the user for review before updating** — what versions the update would bring, caveats, and your recommendation. Proceed only on approval. Present nuanced plans (semantics changes, migrations, restructuring) as **prose to discuss**, not multiple-choice dialogs — those are for routine approvals only (the user dismissed two option-dialogs on 2026-12-10/11, both preferring discussion).

### Step 2 — Update the single pin

```bash
npins update <pin>        # e.g. npins update nixpkgs
git diff npins/sources.json   # confirm only the intended pin changed
```

**Helper pins:** some pins pull their own sub-flake inputs as top-level npins entries (e.g. `nix-amd-ai` has `nix-amd-ai-flake-parts`, `nix-amd-ai-nix-darwin`, `nix-amd-ai-nixpkgs-lib`). Refresh those in the same cycle as their parent pin — they only feed the parent's flake eval, and stale helpers can mismatch the parent's expectations. Check the pin's **Helper pins** line in `docs/UPGRADE.md` to know which entries belong together.

### Step 3 — Build to validate (agent can run this)

```bash
nixos-rebuild build --file . -A nixosConfigurations.frameworkDesktop
```

**Run the build in the background** (the shell tool's background option, i.e. `nohup`-style execution). Builds can run far longer than the foreground timeout — e.g. the 2026-10-23 nixpkgs update took ~20 min (ollama-rocm/llama.cpp dominated), and nix-amd-ai updates source-build FastFlowLM/Lemonade. Backgrounding keeps the session responsive and the output still streams to a log you can read while waiting. If nothing else depends on the build, end your turn — you'll be resumed when it finishes; don't poll.

If the build fails, roll back the pin (`git checkout HEAD~1 npins/sources.json` — or the pre-update commit) and record the failure in the investigation block.

**If the cycle bumped a local package** (anything under `pkgs/`): run the smoke gate before considering it done — `bash <skill-dir>/scripts/pkg-smoke.sh [package]`. It builds the package standalone and asserts the binary's `--version` matches the declared version, which catches (a) untested bumps and (b) stale fetch artifacts/substituted FODs serving old source under a new version (seen 2026-12-10 with allium-tools: "builds with unchanged hashes" is the red-flag smell; the version mismatch is the proof). Packages that can't build standalone are on the script's skip list (`mojo`, `mojo-max`) — extend the list only with a comment explaining why.

### Step 4 — Commit the cycle (agent runs this, before the switch)

```bash
git add npins/sources.json <files you fixed> docs/UPGRADE.md
git commit -m "update(<pin>): <old> -> <new> ..."
```

This is the agent's job, **not** the user's reminder — the commit is the validated-but-not-yet-applied checkpoint that makes a misbehaving switch revertable with attribution. Commit *before* presenting the switch command, never after switching. Include any config fixes the update required (e.g. removed-option fixes in `modules/den.nix`) and the investigation records in `docs/UPGRADE.md`.

**Calibration:** commit immediately for routine pin-only cycles; when the cycle includes **config restructuring** (moving/dropping aspect includes, removing scope blocks), present the diff and wait for the user's approval first — the user review-first preference during the den v0.20.0 migration (2026-12-10) is the template.

**When the cycle relocates an aspect or removes a scope block**, run the usage map — `bash <skill-dir>/scripts/overlay-usage.sh` — and audit **each scope's block separately for consumers in that scope** before removing anything. "Redundant on the host" says nothing about "needed by the user's HM scope" (the 2026-12-10 `allow-unfree` lesson: its HM half authorized discord/bitwarden; only its nixos half was redundant). The full build is the safety net, not the audit substitute.

If a build failure required config fixes (e.g. removed NixOS options in the new nixpkgs), those fixes belong in this commit too — verified against the new pin before committing.

### Step 5 — Present the switch command to the user

```bash
sudo nixos-rebuild switch --file . -A nixosConfigurations.frameworkDesktop
```

The user runs this (agent cannot sudo). Run the readiness gate first — `bash <skill-dir>/scripts/ready-to-switch.sh` — and only present the switch command when it passes (clean git tree; it also prints the target vs running toplevel so provenance-only switches are visible). After switching, walk through the Post-Update Checklist in `docs/UPGRADE.md`.

If the switch hangs at `waiting for exclusive access to the Nix store...`, don't restart from scratch: see the **Store Lock Hangs** section in `docs/UPGRADE.md` (diagnosed 2026-12-10). Quick diagnosis: find the switch's pending `FLOCK WRITE` inode in `/proc/locks`, grep that inode for the `READ` holders, walk each stale daemon child up to its client (`ps -o ppid=`), and exit/kill the stale clients (`nixd-attrset-eval`, orphaned `devenv shell`). Killing daemon *children* via sudo also works; never kill the `nix-daemon` itself.

### Step 6 — Record the outcome

Update the pin's **Latest investigation** block in `docs/UPGRADE.md` with what actually happened (versions landed, breakage, fixes) and refresh the pin's **Updated** date. Also sync the maintenance backlog in [`PLANS.md`](../../../PLANS.md#nixos-updates--maintenance) — move completed items out, note anything discovered during the cycle — so open threads never live only in conversation memory.

## Not part of the workflow

```bash
npins update    # updates ALL pins at once
```

`npins update` with no arguments is a batch refresh: it pulls every pin forward simultaneously, mixing multiple breaking changes into one generation and making rollback attribution impossible. **Do not run it as a routine step.** Only consider it for an intentional, planned full refresh — and even then, prefer stepping through pins individually.

## Key Decisions

| Action | When | Steps |
|--------|------|-------|
| Update nixpkgs | Weekly (tracks unstable) | Investigate → `npins update nixpkgs` → build → commit → present switch for user |
| Update den | Per release | Read [changelog](https://den.oeiuwq.com/releases/) first → `npins update den` → build → commit → present switch for user |
| Roll back a switch | Boot failure | Select previous generation from systemd-boot menu, or ask user to run `sudo nixos-rebuild switch --rollback` |

## Safety Rails

- **Never edit** `npins/sources.json` or `npins/default.nix` manually — always use `npins` CLI.
- **Check the [den changelog](https://den.oeiuwq.com/releases/)** before updating den — breaking changes in aspect syntax or schema are possible.
- **Never bump stateVersion** — it is set once at install time and must stay there. Bumping it does not upgrade existing state; it only changes defaults for newly created state and can silently break services. See [State Version](../../../docs/UPGRADE.md#state-version) in `docs/UPGRADE.md`.
- **Keep your LUKS passphrase** accessible — TPM unlock may break after firmware updates.

## References

- [`docs/UPGRADE.md`](../../../docs/UPGRADE.md) — full upgrade guide with cadence recommendations, **Pin Version Tracking** (per-pin snapshots and latest update investigations), rollback strategies, and post-update checklist
- [den changelog](https://den.oeiuwq.com/releases/)
- [npins](https://github.com/andir/npins)
