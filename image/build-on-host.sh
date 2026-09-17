#!/bin/bash
# Interim equivalent of .github/workflows/image.yml for a Docker host, used until the
# SOURCE_MOODLE_TOKEN secret exists. Same inputs (both repos at one branch), same tag.
# Usage: build-on-host.sh <branch>   with a GHCR token (write:packages) on stdin.
set -euo pipefail
BRANCH=${1:?branch, e.g. lms-4.4-staging}
IFS= read -r TOKEN
AUTH=$(printf 'x-access-token:%s' "$TOKEN" | base64 -w0)
export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0="http.https://github.com/.extraheader" GIT_CONFIG_VALUE_0="Authorization: Basic $AUTH"
W=$(mktemp -d); trap 'rm -rf "$W"; docker logout ghcr.io >/dev/null 2>&1 || true' EXIT
git clone -q --depth 1 -b "$BRANCH" https://github.com/ftulabs/lms_cicd_moodle_site.git "$W/site"
git clone -q --depth 1 -b "$BRANCH" https://github.com/ftulabs/lms_source_moodle.git "$W/site/image/src"
TAG="$BRANCH-src$(git -C "$W/site/image/src" rev-parse --short=7 HEAD)-site$(git -C "$W/site" rev-parse --short=7 HEAD)"
rm -rf "$W/site/image/src/.git"
IMAGE=ghcr.io/ftulabs/lms-moodle-site:$TAG
docker build -q -t "$IMAGE" "$W/site/image"
printf '%s' "$TOKEN" | docker login ghcr.io -u x-access-token --password-stdin >/dev/null
docker push -q "$IMAGE"
echo "$IMAGE"
