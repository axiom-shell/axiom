#!/usr/bin/env bash
# Every check CI runs, grouped by CI's jobs: each job of
# .github/workflows/checks.yml runs `scripts/check_all.sh --ci <job>`, so a
# new check is added here only (verify.sh --all runs all of it; its plain
# run picks from the same checks by what changed, so a new check gets a
# trigger there too). Needs Qt 6's tools, go, shellcheck, luac and jq.
#
#   scripts/check_all.sh [-v] [--ci] [checks|qt|go|scripts …]   no job: all four
#   --ci   also govulncheck (check_go.sh --ci); under GitHub Actions each
#          check's output folds into a group
#   -v, --verbose   every check's whole output (default: one `✓ name` line
#          per passing check, the output of a failing one)
set -uo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root" || exit 1

ci=() jobs=()
for arg in "$@"; do
  case "$arg" in
  --ci) ci=(--ci) ;;
  -v | --verbose) export AXIOM_VERBOSE=1 ;;
  checks | qt | go | scripts) jobs+=("$arg") ;;
  *)
    sed -n '2,12p' "$0" >&2
    exit 2
    ;;
  esac
done
[[ ${#jobs[@]} -eq 0 ]] && jobs=(checks qt go scripts)

failed=()
# The unit tests print only failures, unless the whole output is wanted
quiet=(-q)
[[ -n "${AXIOM_VERBOSE:-}${GITHUB_ACTIONS:-}" ]] && quiet=()
# shellcheck source=lib/steps.sh
source "$root/scripts/lib/steps.sh"

# The generated files the checks read (the schema, for the checks job the
# reference docs, for the qt job the shared fixtures), built once per run;
# check_go.sh builds its own. Only the docs compile the whole binary (their
# rpc-shapes.json), which a qt or scripts job alone doesn't need
docs=(--no-docs)
[[ " ${jobs[*]} " == *" checks "* ]] && docs=()
case " ${jobs[*]} " in
*" qt "*) step "generated files" scripts/generate.sh --fixtures "${docs[@]}" ;;
*" checks "* | *" scripts "*) step "generated files" scripts/generate.sh "${docs[@]}" ;;
esac

json() {
  git ls-files -z '*.json' | xargs -0 -n1 python3 -m json.tool --no-ensure-ascii >/dev/null
}

for job in "${jobs[@]}"; do
  case "$job" in
  checks)
    step "structure" python3 scripts/check_structure.py
    step "names" python3 scripts/check_names.py
    step "engines" python3 scripts/check_engines.py
    step "patterns" python3 scripts/check_patterns.py
    step "sizes" python3 scripts/check_sizes.py
    step "style" python3 scripts/check_style.py
    step "icons" python3 scripts/check_icons.py
    step "docs" python3 scripts/check_docs.py
    step "package lists" python3 scripts/check_packages.py
    step "shaders" python3 scripts/check_shaders.py
    step "json" json
    # Fails on what the pre-commit hook fixes; empty entries only warn
    step "translations" python3 scripts/check_i18n.py
    ;;
  qt)
    step "qmlformat" scripts/check_qmlformat.sh
    step "qmllint" python3 scripts/check_qmllint.py
    step "unit tests" scripts/run_tests.sh "${quiet[@]}"
    ;;
  go)
    step "go" scripts/check_go.sh "${ci[@]}"
    step "shared fixtures" python3 scripts/dev/fixtures.py check
    ;;
  scripts)
    step "shellcheck" shellcheck -x -S warning install.sh scripts/*.sh scripts/lib/*.sh data/greeter/*.sh data/custom-widgets/*.sh scripts/dev/*.sh .githooks/pre-commit
    step "script tests" python3 tests/scripts/test_scripts.py
    step "guard tests" python3 tests/scripts/test_guard.py
    ;;
  esac
done

if [[ ${#failed[@]} -gt 0 ]]; then
  echo "failed: ${failed[*]}"
  exit 1
fi
echo "all checks passed"
