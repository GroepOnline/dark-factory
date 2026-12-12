#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'USAGE'
Usage: install.sh --target-repo <path> [--with-design-skills] [--with-anti-slop]
       install.sh <path>

Linux/macOS equivalent of install.ps1. Copies the product bootstrap pack into a
real app repository. Do not run it inside dark-factory itself.
USAGE
}

target_repo=""
with_design_skills=0
with_anti_slop=0

while (($#)); do
  case "$1" in
    --target-repo|-TargetRepo|-t)
      target_repo="${2:?missing target repo path}"
      shift 2
      ;;
    --with-design-skills|-WithDesignSkills)
      with_design_skills=1
      shift
      ;;
    --with-anti-slop|-WithAntiSlop)
      with_anti_slop=1
      shift
      ;;
    --help|-h)
      usage
      exit 0
      ;;
    -*)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 2
      ;;
    *)
      if [[ -n "$target_repo" ]]; then
        echo "Target repo already set: $target_repo" >&2
        exit 2
      fi
      target_repo="$1"
      shift
      ;;
  esac
done

if [[ -z "$target_repo" ]]; then
  usage >&2
  exit 2
fi
if [[ ! -d "$target_repo" ]]; then
  echo "TargetRepo not found: $target_repo" >&2
  exit 1
fi

script_dir="$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
target_repo="$(CDPATH= cd -- "$target_repo" && pwd -P)"
installer_repo_root="$(CDPATH= cd -- "$script_dir/../.." && pwd -P)"
if [[ "$target_repo" == "$installer_repo_root" ]]; then
  echo "Refusing to install inside the repository that contains the installer: $target_repo" >&2
  exit 1
fi

sed_escape() {
  printf '%s' "$1" | sed -e 's/[\\&|]/\\&/g'
}

mkdir -p \
  "$target_repo/.cursor/rules" \
  "$target_repo/.devin" \
  "$target_repo/scripts" \
  "$target_repo/audit" \
  "$target_repo/docs" \
  "$target_repo/.github/workflows"

cp -f "$script_dir/BUGBOT.md" "$target_repo/BUGBOT.md"
cp -f "$script_dir/dune.md" "$target_repo/.cursor/dune.md"
cp -f "$script_dir/cursor-settings.json" "$target_repo/.cursor/settings.json"
cp -f "$script_dir/devin-config.json" "$target_repo/.devin/config.json"
cp -f "$script_dir/anti-ai-ui.mdc" "$target_repo/.cursor/rules/anti-ai-ui.mdc"
cp -f "$script_dir"/gates/*.mjs "$target_repo/scripts/"
for gate in "$script_dir"/gates/*.mjs; do
  chmod +x "$target_repo/scripts/$(basename "$gate")"
done

git_name="$(git config --global user.name 2>/dev/null || true)"
git_email="$(git config --global user.email 2>/dev/null || true)"
blueprint_tmp="$(mktemp)"
trap 'rm -f "$blueprint_tmp"' EXIT
if [[ -n "$git_name" && -n "$git_email" ]]; then
  printf -v shell_name '%q' "$git_name"
  printf -v shell_email '%q' "$git_email"
  escaped_name="$(sed_escape "$shell_name")"
  escaped_email="$(sed_escape "$shell_email")"
  sed \
    -e "s|{{GIT_NAME}}|$escaped_name|g" \
    -e "s|{{GIT_EMAIL}}|$escaped_email|g" \
    "$script_dir/devin-blueprint.yaml" > "$blueprint_tmp"
else
  sed \
    -e '/git config user\.name {{GIT_NAME}}/d' \
    -e '/git config user\.email {{GIT_EMAIL}}/d' \
    "$script_dir/devin-blueprint.yaml" > "$blueprint_tmp"
  echo "WARN: git user.name/user.email not set globally; cloud sessions will use the default commit identity." >&2
fi
cp -f "$blueprint_tmp" "$target_repo/.devin/blueprint.yaml"

if [[ -f "$target_repo/package.json" && -f "$script_dir/wire-package-scripts.mjs" ]]; then
  node "$script_dir/wire-package-scripts.mjs" "$target_repo/package.json"
fi

product_name="$(basename "$target_repo")"
escaped_product="$(sed_escape "$product_name")"
for pair in \
  "AGENTS.product.md:AGENTS.md" \
  "PRIVATE.product.md:PRIVATE.md" \
  "CLAUDE.product.md:CLAUDE.md"; do
  src="${pair%%:*}"
  dst="${pair##*:}"
  if [[ -f "$script_dir/$src" ]]; then
    sed -e "s|{{PRODUCT}}|$escaped_product|g" "$script_dir/$src" > "$target_repo/$dst"
  fi
done

if [[ ! -e "$target_repo/audit/smells.tsv" && ! -L "$target_repo/audit/smells.tsv" ]]; then
  cp "$script_dir/audit/smells.tsv" "$target_repo/audit/smells.tsv"
fi
cp -f "$script_dir/SELF-IMPROVE.product.md" "$target_repo/docs/SELF-IMPROVE.md"
cp -f "$script_dir/factory-gate.product.yml" "$target_repo/.github/workflows/factory-gate.yml"

echo "Copied BUGBOT.md, .cursor/dune.md, .cursor/settings.json, .cursor/rules/anti-ai-ui.mdc, gates/*.mjs -> scripts/, .devin/blueprint.yaml, .devin/config.json, AGENTS.md, CLAUDE.md, PRIVATE.md, docs/SELF-IMPROVE.md, .github/workflows/factory-gate.yml"
echo "Wired package.json gate scripts when package.json exists. No visual-parity (needs baselines)."

if ((with_design_skills)); then
  (
    cd "$target_repo" || exit 1
    npx --yes skills add poteto/noodle --skill frontend-design --agent universal -y
    npx --yes skills add poteto/noodle --skill make-interfaces-feel-better --agent universal -y
    npx --yes skills add poteto/noodle --skill interaction-design --agent universal -y
  )
fi

if ((with_anti_slop)); then
  (
    cd "$target_repo" || exit 1
    npx --yes skills add dmmulroy/anti-slop --skill install-anti-slop --agent universal -y
  )
fi

cat <<NEXT

Next in an agent session opened on ${target_repo}:
  /create-verification-skill
  schedule daily /maintain-verification-skill
  pin /poteto-mode as the default working mode

Do not arm Autopilot until control-<app> --help works and CI fails a deliberate illegal import.
NEXT
