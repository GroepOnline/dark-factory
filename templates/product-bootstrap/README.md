# Product bootstrap (copy onto a real app)

Do **not** run inside dark-factory. From the dark-factory checkout root, use `bash templates/product-bootstrap/install.sh --target-repo <repo>` on Linux/macOS, `-TargetRepo` with `install.ps1` on Windows, or `scripts/new-product.ps1`.

For **non-web** products, skip the Vite script — copy only the pieces that apply (often Dune + BUGBOT + AGENTS + PRIVATE; skip anti-ai-ui). Layout: `docs/storage-layout.md`. Public lean tip: `docs/lean-public-tip.md`.

## Contents

| Path | Job |
|------|-----|
| `BUGBOT.md` | Soft review bans (Bugbot layer) |
| `cursor-settings.json` | Copied to `.cursor/settings.json`. Enables `pstack` + `cursor-team-kit`. |
| `anti-ai-ui.mdc` | Copied to `.cursor/rules/`. Always-on UI direction + mechanical bans. |
| `gates/*.mjs` | Gate pack copied to `scripts/`. Wired into `package.json` when that file exists. |
| `check-anti-ai-ui.mjs` | Re-exports `gates/check-anti-ai-ui.mjs` (install copies the gates file) |
| `dune.md` | **Dune** five rules + CI checklist (method only) |
| `AGENTS.product.md` | → product `AGENTS.md` |
| `PRIVATE.product.md` | → product `PRIVATE.md` |
| `devin-blueprint.yaml` | Copied to `.devin/blueprint.yaml` - git-backed Devin cloud env (`npm ci` + knowledge: friend-verify, build, factory rules) |
| `devin-config.json` | Copied to `.devin/config.json` - pre-approves git/gh/npm/npx/node/reads so sessions do not stall |
| `install.sh` | Linux/macOS installer. Copies files + optional noodle / anti-slop |
| `install.ps1` | Windows installer. Copies files + optional noodle / anti-slop |
| `PRODUCT-README.md` | 5-bullet spec skeleton. Copy to the product's `README.md` by hand on a fresh repo — install never overwrites a README. The Features list is the whole spec. |

Gate pack (from Control-Glass, kitchen distributes): `anti-ai-ui`, `boundaries`, `dune-footguns`, `file-size`, `bundle-size`, `pr-size`, `a11y`, `commit-lint`, `dead-exports`, `func-length`, `duplicate-code`, `no-barrels`, `import-order`.

Install wires that pack only. Add `visual-parity` after the product has baselines.

`-WithDesignSkills` still installs noodle (`frontend-design`, `make-interfaces-feel-better`, `interaction-design`). `-WithAntiSlop` still installs anti-slop.

Refresh gates from Glass (source of truth) with `scripts/sync-bootstrap-gates.ps1`. Kitchen applies near-cream + terracotta class encodings after the copy.

Naming: kitchen `docs/naming.md`. Layout: `docs/system-map.md`.

## After copy

```text
/create-verification-skill
```

Daily `/maintain-verification-skill`. Pin `/poteto-mode`.
