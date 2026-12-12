#!/usr/bin/env bash
# Render tests of the door-agent chart. No cluster needed: helm template only.
#
#   tests/door-agent-chart/test.sh [CHART]
#
# CHART is the chart directory (default deploy/helm/door-data-plane, needs
# charts/metrics-server: run `helm dependency build` first) or a packaged
# docs/door-agent-<version>.tgz.
#
# Checks:
#   1. defaults render the five production images and DEFAULT_VIEWER_ROLE;
#   2. the values DKS writes reach the five images (each version is a marker);
#   3. doorCD.env is accepted but not rendered (internal domain stays door.local);
#   4. the old keys (image.repository/tag, onboarding, apim) are refused by the schema;
#   5. an unknown key is refused (--set doorAgent.image.tag=x);
#   6. control-plane values and the door-ui install command render.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
chart="${1:-$root/deploy/helm/door-data-plane}"

# Production set (December 2026). Keep in step with values.yaml.
want_agent="docker.io/beopenit/door-agent:${WANT_AGENT_VERSION:-v3.0.23}"
want_defaults=(
  "$want_agent"
  "docker.io/beopenit/door-cd-operator:v3.0.8"
  "docker.io/doorcloud/apim-operator:v3.0.11"
  "docker.io/beopenit/door-helm:v3.0.9"
  "docker.io/beopenit/onboarding-operator-kubernetes:v3.0.2"
)

fail=0
ok()  { echo "ok   $*"; }
ko()  { echo "FAIL $*"; fail=1; }

render() { helm template door "$chart" --namespace door-system "$@"; }

# The five Door images of a render, sorted.
door_images() {
  grep -oE 'image: *"?[^" ]*(door-agent|door-cd-operator|apim-operator|door-helm|onboarding-operator-kubernetes):[^" ]*' \
    | sed -E 's/image: *"?//' | sort -u
}

expect_images() {
  local name="$1"; shift
  local got want
  got="$(door_images < "$tmp/out")"
  want="$(printf '%s\n' "$@" | sort -u)"
  if [ "$got" = "$want" ]; then ok "$name: five images"; else
    ko "$name: images differ"; diff <(echo "$want") <(echo "$got") || true; fi
}

expect_env() {
  local name="$1" var="$2" value="$3"
  if grep -A1 -E "name: $var\$" "$tmp/out" | grep -qE "value: \"?$value\"?\$"; then
    ok "$name: $var=$value"; else ko "$name: $var is not $value"; fi
}

expect_refused() {
  local name="$1"; shift
  if render "$@" > "$tmp/out" 2> "$tmp/err"; then
    ko "$name: rendered, the schema should refuse it"
  elif grep -qiE 'schema|additional propert' "$tmp/err"; then
    ok "$name: refused by the schema"
    grep -E '^- ' "$tmp/err" | sed 's/^/       /' || true
  else
    ko "$name: failed, but not on the schema"; cat "$tmp/err"
  fi
}

tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT

# 1. defaults
render > "$tmp/out"
expect_images "defaults" "${want_defaults[@]}"
expect_env "defaults" DEFAULT_VIEWER_ROLE door-viewer-cluster-role

# 2 and 3. DKS values
render -f "$here/dks-values.yaml" > "$tmp/out"
expect_images "dks values" \
  docker.io/beopenit/door-agent:t-agent \
  docker.io/beopenit/door-cd-operator:t-cd \
  docker.io/doorcloud/apim-operator:t-apim \
  docker.io/beopenit/door-helm:t-helm \
  docker.io/beopenit/onboarding-operator-kubernetes:t-onb
expect_env "dks values" DEFAULT_VIEWER_ROLE door-viewer-cluster-role
expect_env "dks values (doorCD.env not rendered)" DEFAULT_INTERNAL_GATEWAY_DOMAIN door.local

# 4 and 5. schema
expect_refused "old DKS keys" -f "$here/dks-values-old-keys.yaml"
expect_refused "doorAgent.image.tag" --set doorAgent.image.tag=x

# 6. other callers
render -f "$here/control-plane-values.yaml" > "$tmp/out"
ok "control-plane values render"
render --set doorAgent.metricServer=true --set global.doorAPI.externalUrl=https://api.example.com \
  --set doorAgent.kafka.brokers=kafka.example.com:9094 > "$tmp/out"
ok "door-ui install command renders"

if [ "$fail" -ne 0 ]; then echo "door-agent chart tests: FAILED"; exit 1; fi
echo "door-agent chart tests: passed"
