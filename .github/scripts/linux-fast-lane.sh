#!/usr/bin/env bash
set -euo pipefail

runtime_dir=$(realpath "$1")
output_dir=$(realpath -m "$2")
project_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)

export BC_ARTIFACTS_DIR="${BC_ARTIFACTS_DIR:-$output_dir/artifacts}"
export BC_ARTIFACT_URL=skip
export BC_CLEAR_ALL_APPS=selective
export COMPOSE_PROJECT_NAME="${COMPOSE_PROJECT_NAME:-bc2adls-linux}"

mkdir -p "$output_dir"
rm -f "$output_dir/junit.xml"
work_dir=$(mktemp -d "$output_dir/build.XXXXXX")
stack_started=false

cleanup() {
  local status=$?
  if [[ "$stack_started" == true ]]; then
    if (( status != 0 )); then
      docker compose logs --no-color --tail=100 bc sql || true
    fi
    docker compose down --volumes --remove-orphans || true
  fi
  rm -rf -- "$work_dir"
}
trap cleanup EXIT

# Copy the sources so applying AL-Go's repo version leaves the checkout clean.
cp -a "$project_dir/businessCentral" "$project_dir/.assets" "$work_dir/"
app_dir="$work_dir/businessCentral/app"
test_dir="$work_dir/businessCentral/test"
version=$(jq -er '.repoVersion | select(test("^[0-9]+\\.[0-9]+$")) + ".0.0"' "$project_dir/.AL-Go/settings.json")
jq --arg version "$version" '.version = $version' "$app_dir/app.json" > "$work_dir/app.json"
mv "$work_dir/app.json" "$app_dir/app.json"

cd "$runtime_dir"
bash scripts/download-artifacts.sh sandbox "$BC_VERSION" "$BC_COUNTRY" "$BC_ARTIFACTS_DIR"
manifests=(--app-json "$app_dir/app.json" --app-json "$test_dir/app.json")
BC_KEEP_APP_IDS=$(python3 scripts/resolve-keep-app-ids.py "${manifests[@]}" \
  --app-json extensions/TestRunnerExtension/app.json --artifact-dir "$BC_ARTIFACTS_DIR")
export BC_KEEP_APP_IDS

bash scripts/compose-pull.sh
if [[ "${BC_USE_ADAPTIVE_HOOK:-1}" == 1 ]]; then
  # Use the same startup-hook overlay as AJEApps on the matching public image.
  mkdir "$work_dir/image"
  dotnet build src/StartupHook/StartupHook.csproj -c Release -o "$work_dir/hook"
  cp "$work_dir/hook/StartupHook.dll" "$work_dir/image/"
  docker build --build-arg BASE_IMAGE="$BC_RUNNER_IMAGE" --tag bc2adls-linux-hook -f - "$work_dir/image" <<'DOCKERFILE'
ARG BASE_IMAGE
FROM ${BASE_IMAGE}
COPY StartupHook.dll /bc/hook/StartupHook.dll
DOCKERFILE
  export BC_RUNNER_IMAGE=bc2adls-linux-hook
fi

stack_started=true
docker compose up -d --no-build

# Compile while the test database and service tier start up.
compiler_environment=$(bash scripts/install-al-compiler.sh "$BC_VERSION")
eval "$compiler_environment"
symbols="$work_dir/symbols"
python3 scripts/stage-symbols.py "${manifests[@]}" --artifact-dir "$BC_ARTIFACTS_DIR" --out-dir "$symbols"
"$AL_BIN_DIR/AL" compile "/project:$app_dir" "/packagecachepath:$symbols" "/out:$symbols/bc2adls.app"
"$AL_BIN_DIR/AL" compile "/project:$test_dir" "/packagecachepath:$symbols" "/out:$work_dir/bc2adls-tests.app"

bash scripts/wait-for-bc-healthy.sh 15
source scripts/publish-app.sh
bc_publish_app "$symbols/bc2adls.app"
bash scripts/run-tests.sh --app "$work_dir/bc2adls-tests.app" --junit-output "$output_dir/junit.xml" --timeout 10

python3 - "$work_dir/bc2adls-tests.app" "$output_dir/junit.xml" <<'PY'
import json
import sys
import xml.etree.ElementTree as ET
from zipfile import ZipFile

with ZipFile(sys.argv[1]) as package:
    symbols = json.loads(package.read("SymbolReference.json"))
expected = sum(
    any(attribute["Name"].lower() == "test" for attribute in method.get("Attributes", []))
    for codeunit in symbols["Codeunits"]
    for method in codeunit.get("Methods", [])
)
results = ET.parse(sys.argv[2])
cases = results.findall(".//testcase")
if not expected or len(cases) != expected:
    raise SystemExit(f"Expected {expected} AL tests, found {len(cases)} JUnit results.")
if any(case.find(tag) is not None for case in cases for tag in ("failure", "error", "skipped")):
    raise SystemExit("Every AL test must pass.")
print(f"All {expected} AL tests passed.")
PY
