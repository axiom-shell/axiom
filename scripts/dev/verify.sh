#!/usr/bin/env bash
# The loop to run after changing anything: checks what changed against HEAD
# (plus new files), the way CI will, and shows what the live shell logged.
#
#   0. builds the generated files (scripts/generate.sh: the schema from
#      qml/config/schema/, the binary's embedded copies, the reference docs in
#      docs/dev/generated, and the shared fixtures when a
#      change touches what they're recorded from)
#   1. formats changed QML with Qt 6's qmlformat, writing in place so the
#      file keeps its inode and the running shell still reloads it
#   2. check_structure, check_names, check_engines, check_patterns, check_sizes, check_icons, check_docs
#      and check_packages (a few seconds) on every change, then those of
#      check_all.sh's other checks
#      the change reaches, a deletion or a check script's own change
#      included (a new check there gets a trigger here): qmllint, JSON
#      validity, the unit tests the change touches (QML, and the
#      test_scripts.py classes of a changed script), the Go checks (backend/:
#      go generate, gofmt, vet, staticcheck, tests), shellcheck, i18n
#   3. the shell's warnings and errors since its last reload
#   4. warnings: a missing pre-commit hook
#
# Quiet: a passing check prints `✓ name`, a failing one `✗ name` and its
# output, the shell log only its warnings and errors (identical ones counted).
#
#   scripts/dev/verify.sh             what changed since HEAD
#   scripts/dev/verify.sh --all       every check on everything (check_all.sh)
#   scripts/dev/verify.sh -v          every check's whole output (also with --all)
set -uo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$root" || exit 1
# shellcheck source=../lib/qt_paths.sh
source "$root/scripts/lib/qt_paths.sh"

all=0 verbose=()
for arg in "$@"; do
  case "$arg" in
  --all) all=1 ;;
  -v | --verbose)
    verbose=(-v)
    export AXIOM_VERBOSE=1
    ;;
  *)
    sed -n '2,28p' "$0" >&2
    exit 2
    ;;
  esac
done
[[ $all -eq 1 ]] && exec scripts/check_all.sh "${verbose[@]}"

# Deleted files included, a rename's old path too (--no-renames): they
# trigger the checks too (a step reading a file skips the gone ones)
mapfile -t changed < <({
  git diff --no-renames --name-only HEAD
  git ls-files -o --exclude-standard
} | sort -u)

if [[ ${#changed[@]} -eq 0 ]]; then
  echo "nothing changed since HEAD (a committed branch: scripts/dev/verify.sh --all)"
  exit 0
fi

failed=()
# shellcheck source=../lib/steps.sh
source "$root/scripts/lib/steps.sh"
# The unit tests print only failures, unless the whole output is wanted
quiet=(-q)
[[ -n "${AXIOM_VERBOSE:-}" ]] && quiet=()
# say: a line only the verbose run prints
say() { [[ -z "${AXIOM_VERBOSE:-}" ]] || echo "$@"; }

qml=() tests=() shells=() script_tests=() schema=0 go=0 fixtures=0 lint=0 i18n=0 qmlformat=0 shaders=0
for f in "${changed[@]}"; do
  case "$f" in
  *.qml) qml+=("$f") lint=1 i18n=1 ;;
  *.sh | .githooks/*) [[ -f "$f" ]] && shells+=("$f") ;;
  esac
  case "$f" in
  scripts/check_qmllint.py | scripts/qmllint-baseline.json | scripts/qml_modules.py) lint=1 ;;
  scripts/check_i18n.py | qml/config/i18n/*) i18n=1 ;;
  scripts/check_go.sh) go=1 ;;
  scripts/check_qmlformat.sh) qmlformat=1 ;;
  qml/components/surfaces/wallpaper/shaders/* | qml/components/hosts/chrome/shaders/* | scripts/check_shaders.py) shaders=1 ;;
  esac
  case "$f" in
  qml/components/methods/SchemaValidation.qml) schema=1 go=1 ;;
  qml/config/schema/* | backend/internal/schema/*) schema=1 go=1 ;;
  # The bind actions' functions, which the binary's port replays
  # (backend/internal/compositor/render's shared cases)
  qml/components/methods/BindActions.qml) go=1 ;;
  esac
  # backend/ and the repo files the binary embeds (backend/tools/syncassets)
  case "$f" in
  backend/* | qml/config/json/backend.json | qml/config/json/theme-defaults.json) go=1 ;;
  # The contrast pairs the Go side (palette) and tst_Tone both read
  tests/fixtures/style/contrast.json) go=1 ;;
  # The shared fixtures: both sides replay them (docs/dev/testing.md › Shared fixtures)
  tests/Shared.qml | tests/RepoFiles.qml | scripts/dev/fixtures.py | scripts/generate.sh) go=1 fixtures=1 tests+=(Shared) ;;
  esac
  case "$f" in
  # Files tst_EngineTrace loads besides its own
  qml/services/core/IpcTarget.qml | tests-layout/stubs/qs/services/core/BackendManager.qml) tests+=(EngineTrace) ;;&
  # The root and bar helpers the placement golden runs (the manifest maps the placement folder's)
  qml/components/methods/chrome/SurfaceOutline.qml | qml/components/methods/PopoutGeometry.qml | qml/components/methods/ScreenEdge.qml | qml/components/methods/bar/*.qml) tests+=(PlacementMatrix) ;;&
  # The root helpers the chrome golden runs: the edge mapping and the blur region's placing
  qml/components/methods/ScreenEdge.qml | qml/components/methods/Utils.qml) tests+=(ChromeMatrix) ;;&
  # (`*` crosses `/`: a domain helper under methods/<domain>/ matches too)
  qml/components/methods/*.qml)
    name="$(basename "$f" .qml)"
    [[ -f "tests/tst_$name.qml" || -f "tests-layout/tst_$name.qml" ]] && tests+=("$name")
    ;;
  # The row runner: its own test, and OSDSystems, which uses its compare
  tests/EngineRows.qml) tests+=(EngineRows OSDSystems) ;;
  tests/enginerows/*) tests+=(EngineRows) ;;
  # The golden check: its own test and the goldens that use it
  tests/GoldenMatrix.qml) tests+=(GoldenMatrix BarStyleMatrix BarMatrix PlacementMatrix ChromeMatrix) ;;
  tests/SweepBudget.qml) tests+=(BarInvariants PlacementInvariants) ;;
  # The bar fixtures the placement golden builds its bar sets from
  tests/bar/Fixtures.js) tests+=(PlacementMatrix) ;;
  tests/*/*.js)
    name="$(basename "$f" .js)"
    [[ -f "tests/tst_$name.qml" ]] && tests+=("$name")
    ;;
  tests/tst_*.qml | tests-layout/tst_*.qml)
    name="$(basename "$f" .qml)"
    [[ -f "$f" ]] && tests+=("${name#tst_}")
    ;;
  # A piece, a form control or a tool-page piece runs the layout harness (tests-layout/)
  qml/components/reusable/* | qml/components/forms/* | qml/components/views/base/* | qml/components/content/base/* | qml/components/content/parts/KeyboardMap.qml | qml/config/Style.qml | qml/config/Widget.qml | tests-layout/*) tests+=(TextFit MenuRow Pieces) ;;
  # A theme or a style fixture runs the pair sweep before CI does
  qml/config/themes/* | qml/config/json/theme-defaults.json | tests/fixtures/style/*) tests+=(StyleTokens Tone) ;;
  esac
  # tests/scripts/test_scripts.py's classes for each script (the whole
  # file takes ~15 s); a new script with tests gets a line here
  case "$f" in
  qml/config/themes/* | qml/config/json/theme-defaults.json | scripts/gen_theme_template.py | tests/fixtures/style/themes.json) script_tests+=(Themes) ;;
  qml/config/Style.qml) script_tests+=(StyleLayer) ;;
  data/templates/nvim/*) script_tests+=(NvimModule) ;;
  data/greeter/*) script_tests+=(GreeterShim GreeterSession) ;;
  data/custom-widgets/habits.sh) script_tests+=(HabitsScript) ;;
  scripts/check_sizes.py) script_tests+=(CheckSizes) ;;
  scripts/dev/new_names.py) script_tests+=(NewNames) ;;
  scripts/dev/fixtures.py) script_tests+=(FixturesGolden) ;;
  scripts/run_tests.sh) script_tests+=(RunTests) ;;
  scripts/check_icons.py) script_tests+=(CheckIcons) ;;
  scripts/check_structure.py | scripts/structure-baseline.json | scripts/structure-exceptions.json | scripts/quickshell-exceptions.json | scripts/bar-widget-exceptions.json | scripts/ui-local-exceptions.json) script_tests+=(CheckStructure CheckStyle) ;;
  scripts/qml_modules.py) script_tests+=(CheckStructure CheckStyle Ratchet CheckQmllint CheckEngines CheckNames CheckPatterns CheckDocs) ;;
  scripts/check_engines.py) script_tests+=(CheckEngines CheckPatterns GenDocsEngines) ;;
  scripts/check_names.py | scripts/names.json | scripts/names-exceptions.json | scripts/names-baseline.json) script_tests+=(CheckNames CheckStructure CheckDocs NewNames) ;;
  scripts/engines.json | scripts/engines-baseline.json | scripts/engines-exceptions.json) script_tests+=(CheckEngines) ;;
  scripts/check_patterns.py | scripts/patterns.json | scripts/patterns-exceptions.json | scripts/patterns-baseline.json) script_tests+=(CheckPatterns Manifests) ;;
  scripts/manifests.py) script_tests+=(Manifests CheckEngines CheckNames CheckPatterns CheckDocs NewNames GenDocsEngines) ;;
  scripts/check_style.py | scripts/style-exceptions.json) script_tests+=(CheckStyle) ;;
  scripts/check_docs.py) script_tests+=(CheckDocs) ;;
  scripts/check_i18n.py) script_tests+=(CheckI18n) ;;
  scripts/check_qmllint.py) script_tests+=(CheckQmllint Ratchet) ;;
  scripts/check_packages.py) script_tests+=(CheckPackages) ;;
  scripts/check_shaders.py) script_tests+=(CheckShaders) ;;
  scripts/gen_docs.py) script_tests+=(RpcShapes ConfigUsage CheckEngines CheckPatterns CheckStructure GenDocsEngines) ;;
  tests/scripts/test_scripts.py) script_tests+=(all) ;;
  esac
done
[[ $schema -eq 1 ]] && tests+=(Config) i18n=1
# The engine and pattern manifests' mapping (scripts/manifests.py --tests-for): appended
# through a separate array, so the loop's names stay
mapfile -t mapped < <(python3 scripts/manifests.py --tests-for "${changed[@]}")
tests+=("${mapped[@]}")

reloads_before=$(scripts/log.sh --all 2>/dev/null | grep -c "Reloading configuration" || true)

# 1. Format in place (cat > keeps the inode; -i would replace the file)
formatted=0
if [[ ${#qml[@]} -gt 0 ]]; then
  say "── qmlformat (${#qml[@]} changed QML files)"
  for f in "${qml[@]}"; do
    [[ -f "$f" ]] || continue
    out="$("$qt_bin/qmlformat" "$f")" || {
      failed+=("qmlformat $f")
      continue
    }
    if [[ "$out" != "$(cat "$f")" ]]; then
      printf '%s\n' "$out" >"$f"
      echo "formatted $f"
      formatted=1
    fi
  done
  [[ $formatted -eq 0 ]] && say "already formatted"
fi

# 2. Checks (the generated files built first: the docs and checks read
# them). The Go checks build them first themselves, with the fixtures (a
# schema or fixtures change sets go too), so they run first instead
if [[ $go -eq 1 ]]; then
  step "go" scripts/check_go.sh --fix
else
  step "generated files" scripts/generate.sh
fi
if [[ $qmlformat -eq 1 ]]; then
  step "qmlformat (every file)" scripts/check_qmlformat.sh
fi
step "structure" python3 scripts/check_structure.py
step "names" python3 scripts/check_names.py
step "engines" python3 scripts/check_engines.py
step "patterns" python3 scripts/check_patterns.py
step "sizes" python3 scripts/check_sizes.py
step "style" python3 scripts/check_style.py
# Warnings only (they never fail): show the size ones in the files you changed
if [[ -z "${AXIOM_VERBOSE:-}" && ${#qml[@]} -gt 0 ]]; then
  python3 scripts/check_sizes.py | grep -F -f <(printf '%s:\n' "${qml[@]}") | sort -u | head -n 10 | sed 's/^/  size warning: /' || true
fi
step "icon names" python3 scripts/check_icons.py
step "doc citations" python3 scripts/check_docs.py
step "package lists" python3 scripts/check_packages.py
if [[ $shaders -eq 1 ]]; then
  step "shaders" python3 scripts/check_shaders.py
fi
if [[ $lint -eq 1 ]]; then
  step "qmllint" python3 scripts/check_qmllint.py
fi
mapfile -t jsons < <(printf '%s\n' "${changed[@]}" | grep '\.json$')
if [[ ${#jsons[@]} -gt 0 ]]; then
  step "json" bash -c 'for f; do [[ -f "$f" ]] || continue; python3 -m json.tool --no-ensure-ascii "$f" >/dev/null || exit 1; done' _ "${jsons[@]}"
fi
if [[ ${#tests[@]} -gt 0 ]]; then
  mapfile -t tests < <(printf '%s\n' "${tests[@]}" | sort -u)
  step "unit tests (${tests[*]})" scripts/run_tests.sh "${quiet[@]}" "${tests[@]}"
fi
if [[ ${#script_tests[@]} -gt 0 ]]; then
  if grep -qx all <<<"$(printf '%s\n' "${script_tests[@]}")"; then
    step "script tests (all)" python3 tests/scripts/test_scripts.py
  else
    mapfile -t script_tests < <(printf '%s\n' "${script_tests[@]}" | sort -u)
    step "script tests (${script_tests[*]})" python3 tests/scripts/test_scripts.py "${script_tests[@]}"
  fi
fi
if grep -qE '^(\.claude/hooks/|\.claude/skills/orchestrate/|tests/scripts/test_guard\.py|\.claude/skills/keep-order/|\.claude/skills/review-branch/|\.claude/templates/)' <<<"$(printf '%s\n' "${changed[@]}")"; then
  step "guard tests" python3 tests/scripts/test_guard.py
fi
if [[ $fixtures -eq 1 ]]; then
  step "shared fixtures" python3 scripts/dev/fixtures.py check
fi
if [[ ${#shells[@]} -gt 0 ]]; then
  step "shellcheck" shellcheck -x -S warning "${shells[@]}"
fi
if [[ $i18n -eq 1 ]]; then
  # Warnings only: a new key is absent from qml/config/i18n/ until the
  # pre-commit hook adds it (check_all.sh fails on that)
  if out="$(python3 scripts/check_i18n.py 2>&1)"; then
    echo "✓ translations"
  else
    echo "! translations (the pre-commit hook fills these in; warning only)"
    tail -n 15 <<<"$out"
  fi
fi

# 3. The live shell: wait briefly for the reload the formatting triggered
# (a save's came before this script started), then show what it logged
if [[ ${#qml[@]} -gt 0 || $schema -eq 1 ]] && command -v qs >/dev/null; then
  for _ in 1 2 3 4 5 6; do
    [[ $formatted -eq 1 ]] || break
    now=$(scripts/log.sh --all 2>/dev/null | grep -c "Reloading configuration" || true)
    [[ $now -gt $reloads_before ]] && break
    sleep 0.5
  done
  sleep 1
  if [[ -n "${AXIOM_VERBOSE:-}" ]]; then
    echo "── shell log since the last reload"
    scripts/log.sh || true
  elif problems="$(scripts/log.sh --problems 2>/dev/null)" && [[ -n "$problems" ]]; then
    echo "! shell log since the last reload (warnings and errors; if it looks stale, see docs/dev/testing.md › Reloads and logs)"
    echo "$problems"
  else
    echo "✓ shell log"
  fi
fi

# 4. Warnings, never failures
if [[ "$(git config core.hooksPath)" != ".githooks" ]]; then
  echo "warning: the pre-commit hook isn't set up, so commits can carry stale translation files and theme template:"
  echo "  git config core.hooksPath .githooks"
fi

if [[ ${#failed[@]} -gt 0 ]]; then
  echo "failed: ${failed[*]}"
  exit 1
fi
echo "verify ok"
