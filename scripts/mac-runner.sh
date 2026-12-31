#!/bin/bash
# Lets this Mac build the next pull request of the repository owner, instead of waiting for
# one of GitHub's Macs. Start it, then open the pull request. Ctrl+C stops it at any time.
#
# The build runs in a fresh virtual machine with macOS 26. Of this Mac's files it only sees
# copies of a few downloads. It takes one job, then the machine is deleted. Everybody
# else's pull requests keep using GitHub's Macs, see `runs-on` in .github/workflows/tests.yml.
#
# With `--download` it only prepares the next build, for example while you have fast internet:
# it downloads the big packages, and updates Homebrew in the saved virtual machine.
#
# Needs `brew install openai/tools/tart` and `gh auth login`. The first start downloads 27 GB.
set -euo pipefail

repo=SalahiAltinci/homebrew-tap
image=ghcr.io/cirruslabs/macos-tahoe-base@sha256:f747a1980f560701c3f91ea5559371df4d12d2ff78a4b0bf34ba2d48135bb51a
clean=macos-26-clean
downloads=~/Library/Caches/mac-runner
minutes_without_job=10
# Not predictable, so a workflow cannot ask for this Mac in advance.
name=mac-$(openssl rand -hex 8)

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
  rm -rf "${log:-}" "${packages:-}"
  say "The virtual machine is deleted, and this Mac takes no more jobs."
}

# Starts a new copy of the saved machine. Takes more options for `tart run`.
start_machine()
{
  say "Starting the virtual machine"
  tart clone "${clean}" "${name}"
  tart set "${name}" --cpu 8 --memory 16384
  tart run --no-graphics --no-audio --no-clipboard "$@" "${name}" &
  machine=$!
  caffeinate -i -w $$ &
  for _ in {1..90}
  do
    tart exec "${name}" /usr/bin/true 2>/dev/null && break
    sleep 2
  done
  tart exec "${name}" /usr/bin/sw_vers -productVersion
}

machines="$(tart list --quiet)"
if ! grep -qx "${clean}" <<<"${machines}"
then
  say "Downloading macOS 26"
  tart clone "${image}" "${clean}"
fi

# Rust and LLVM are more than 500 MB, and every machine starts without them. The Homebrew of
# this Mac keeps them between the builds, and its `brew cleanup` deletes old versions.
say "Downloading Rust, if there is a new version"
for_machine=(--os=tahoe --arch=arm)
dependencies="$(brew deps "${for_machine[@]}" rust)"
formulae=(rust)
while read -r formula; do formulae+=("${formula}"); done <<<"${dependencies}"
brew fetch --quiet "${for_machine[@]}" "${formulae[@]}"

say "Downloading GitHub's runner, if there is a new version"
runner="$(
  gh api repos/actions/runner/releases/latest --jq \
    '.assets[] | select(.name | test("^actions-runner-osx-arm64-[0-9.]+tar.gz$")) | "\(.browser_download_url) \(.digest)"'
)"
read -r url digest <<<"${runner}"
archive="${downloads}/$(basename "${url}")"
mkdir -p "${downloads}"
find "${downloads}" -type f ! -path "${archive}*" -delete
if [[ ! -f "${archive}" ]]
then
  # Continues where an earlier download stopped.
  curl -fL --retry 5 -C - -o "${archive}.part" "${url}"
  if ! shasum -a 256 -c - <<<"${digest#sha256:}  ${archive}.part"
  then
    rm -f "${archive}.part"
    exit 1
  fi
  mv "${archive}.part" "${archive}"
fi

trap clean_up EXIT
trap 'exit 130' INT TERM HUP

if [[ "${1:-}" == "--download" ]]
then
  # All branches, because the build fetches them too. The Ruby packages are for `brew test-bot`,
  # whose cleanup keeps them. They turn on the developer mode, which a new user does not have.
  # shellcheck disable=SC2016 # These variables belong to the virtual machine.
  update='set -euo pipefail
brew update
git -C "$(brew --repository)" fetch --quiet --force --tags origin "+refs/heads/*:refs/remotes/origin/*"
brew install-bundler-gems --add-groups=ast,audit,bottle,formula_test,livecheck,style
brew developer off
brew --version'
  start_machine
  say "Updating Homebrew in it"
  tart exec "${name}" /bin/bash -lc "${update}"
  # Shut down from the inside, so that everything is on the disk.
  tart exec "${name}" /usr/bin/sudo /sbin/shutdown -h now || true
  wait "${machine}"
  # The old machine stays until here, in case something fails.
  trap '' INT TERM HUP
  tart delete "${clean}"
  tart rename "${name}" "${clean}"
  trap - EXIT
  say "Ready for the next build."
  exit 0
fi

log=$(mktemp -t mac-runner)
packages=$(mktemp -d -t mac-runner)
mkdir "${packages}/homebrew"
brew --cache "${for_machine[@]}" "${formulae[@]}" |
  while read -r file; do cp -c "${file}" "${packages}/homebrew/"; done
cp -c "${archive}" "${packages}/runner.tar.gz"

start_machine --dir="packages:${packages}:ro"

say "Connecting it to ${repo} for one job"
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
read -r config
packages="/Volumes/My Shared Files/packages"
# Belongs to Tart. `brew doctor` accepts no unknown libraries there, and no build needs it.
sudo rm -f /usr/local/lib/TartMetalCapabilities.dylib
# Git waits very long for a connection that hangs. Like this it gives up after a minute, and the
# build tries again.
git config --global http.lowSpeedLimit 1000
git config --global http.lowSpeedTime 60
mkdir -p ~/Library/Caches/Homebrew/downloads
cp "$packages/homebrew/"* ~/Library/Caches/Homebrew/downloads/
mkdir ~/runner && cd ~/runner
tar -xzf "$packages/runner.tar.gz"
exec ./run.sh --jitconfig "$config"'
say "Ready. Open or update the pull request now."
# The configuration is a secret, so it does not go through the command line.
printf '%s\n' "${config}" |
  tart exec -i "${name}" /bin/bash -lc "${in_machine}" 2>&1 | tee "${log}" &
# In the background, because Bash reacts to signals only while it waits like this.
wait $!
grep -q "completed with result: Succeeded" "${log}"
