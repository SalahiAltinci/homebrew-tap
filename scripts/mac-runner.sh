#!/bin/bash
# Lets this Mac build the next pull request of the repository owner, instead of waiting for
# one of GitHub's Macs. Start it, then open the pull request. Ctrl+C stops it at any time.
#
# The build runs in a fresh virtual machine with macOS 26, which cannot see the files of
# this Mac. It takes one job, then the machine is deleted. Everybody else's pull requests
# keep using GitHub's Macs, see `runs-on` in .github/workflows/tests.yml.
#
# Needs `brew install openai/tools/tart` and `gh auth login`. The first start downloads 27 GB.
set -euo pipefail

repo=SalahiAltinci/homebrew-tap
image=ghcr.io/cirruslabs/macos-tahoe-base@sha256:f747a1980f560701c3f91ea5559371df4d12d2ff78a4b0bf34ba2d48135bb51a
clean=macos-26-clean
minutes_without_job=10
# Not predictable, so a workflow cannot ask for this Mac in advance.
name=mac-$(openssl rand -hex 8)
log=$(mktemp -t mac-runner)

say() { printf '\033[1m%s\033[0m\n' "$*"; }

clean_up()
{
  trap - EXIT
  trap '' INT TERM HUP
  say "Stopping."
  gh variable delete MAC_RUNNER -R "${repo}" 2>/dev/null || true
  [[ -z "${watchdog:-}" ]] || kill "${watchdog}" 2>/dev/null || true
  tart stop "${name}" 2>/dev/null || true
  tart delete "${name}" 2>/dev/null || true
  # Still there if it never got a job.
  gh api "repos/${repo}/actions/runners" --jq ".runners[] | select(.name == \"${name}\") | .id" |
    while read -r id; do gh api -X DELETE "repos/${repo}/actions/runners/${id}"; done || true
  rm -f "${log}"
  say "The virtual machine is deleted, and this Mac takes no more jobs."
}
trap clean_up EXIT
trap 'exit 130' INT TERM HUP

machines="$(tart list --quiet)"
if ! grep -qx "${clean}" <<<"${machines}"
then
  say "Downloading macOS 26"
  tart clone "${image}" "${clean}"
fi

say "Starting the virtual machine"
tart clone "${clean}" "${name}"
tart set "${name}" --cpu 8 --memory 16384
tart run --no-graphics --no-audio --no-clipboard "${name}" &
caffeinate -i -w $$ &
for _ in {1..90}
do
  tart exec "${name}" /usr/bin/true 2>/dev/null && break
  sleep 2
done
tart exec "${name}" /usr/bin/sw_vers -productVersion

say "Connecting it to ${repo} for one job"
runner="$(
  gh api repos/actions/runner/releases/latest --jq \
    '.assets[] | select(.name | test("^actions-runner-osx-arm64-[0-9.]+tar.gz$")) | "\(.browser_download_url) \(.digest)"'
)"
read -r url digest <<<"${runner}"
config=$(gh api -X POST "repos/${repo}/actions/runners/generate-jitconfig" \
  -f name="${name}" -F runner_group_id=1 -f "labels[]=${name}" --jq .encoded_jit_config)
gh variable set MAC_RUNNER -R "${repo}" --body "${name}"

(
  sleep $((minutes_without_job * 60))
  grep -q "Running job" "${log}" || {
    say "No job for ${minutes_without_job} minutes."
    kill -TERM $$
  }
) &
watchdog=$!

# shellcheck disable=SC2016 # These variables belong to the virtual machine.
in_machine='set -euo pipefail
read -r url; read -r digest; read -r config
# Belongs to Tart. `brew doctor` accepts no unknown libraries there, and no build needs it.
sudo rm -f /usr/local/lib/TartMetalCapabilities.dylib
mkdir ~/runner && cd ~/runner
curl -fsSLo runner.tar.gz "$url"
echo "${digest#sha256:}  runner.tar.gz" | shasum -a 256 -c -
tar -xzf runner.tar.gz
exec ./run.sh --jitconfig "$config"'
say "Ready. Open or update the pull request now."
# The configuration is a secret, so it does not go through the command line.
printf '%s\n' "${url}" "${digest}" "${config}" |
  tart exec -i "${name}" /bin/bash -lc "${in_machine}" 2>&1 | tee "${log}" &
# In the background, because Bash reacts to signals only while it waits like this.
wait $!
grep -q "completed with result: Succeeded" "${log}"
