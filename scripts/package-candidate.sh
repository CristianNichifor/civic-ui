#!/usr/bin/env bash
set -euo pipefail

out=${1:?output directory required}
[[ $GITHUB_REPOSITORY == CristianNichifor/civic-ui ]]
[[ $GITHUB_REF == refs/heads/dev ]]
[[ $GITHUB_SHA =~ ^[0-9a-f]{40}$ && $GITHUB_SHA == "$(git rev-parse HEAD)" ]]
[[ $GITHUB_RUN_ID =~ ^[1-9][0-9]*$ && $GITHUB_RUN_ATTEMPT =~ ^[1-9][0-9]*$ ]]

site=artifacts/react19/dist
[[ ! -L artifacts && ! -L artifacts/react19 ]]
[[ -d $site && ! -L $site && -s $site/showcase.html ]]
# Limit the payload to the Vite public files. Fail on links and unexpected files.
unexpected=$(find "$site" -mindepth 1 -regextype posix-extended ! \
  \( \( -type d -path "$site/assets" \) -o \
     \( -type f -links 1 -regex "$site/((index|locale|site|showcase)[.]html|assets/[A-Za-z0-9_-]+[.](css|js))" \) \) -print -quit)
[[ -z $unexpected ]]
compgen -G "$site/assets/*.js" >/dev/null
compgen -G "$site/assets/*.css" >/dev/null

mkdir -- "$out"
# Pages serves the React 19 showcase at / and leaves the fixture build untouched.
stage=$(mktemp -d)
trap 'rm -rf -- "$stage"' EXIT
cp -R "$site/." "$stage/"
cp "$stage/showcase.html" "$stage/index.html"
site=$stage
tar --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner \
  -C "$site" -czf "$out/candidate.tar.gz" .
digest=$(sha256sum < "$out/candidate.tar.gz")
jq -n --arg hash "${digest%% *}" '{
  schema: 1, repository: env.GITHUB_REPOSITORY, source_ref: env.GITHUB_REF,
  commit: env.GITHUB_SHA, artifact_sha256: $hash, gate: "staging",
  run_id: env.GITHUB_RUN_ID, run_attempt: env.GITHUB_RUN_ATTEMPT
}' > "$out/candidate.json"
