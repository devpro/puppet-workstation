#!/usr/bin/env bash
# Runs the module with the Ruby of Windows, from WSL, so that a change is tested on native Windows without leaving Linux.
# Windows cannot run Ruby from a folder of the distribution, so the working tree is copied under %TEMP% first.
# --check runs the tests, and applies examples/init.pp two times, the second with no change.
# A command runs with bundle exec in that copy, for example puppet apply --noop --modulepath spec\fixtures\modules examples\init.pp.
#
# Usage: scripts/run_on_windows.sh --check
#        scripts/run_on_windows.sh <command> [<argument>...]
#        scripts/run_on_windows.sh --remove
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
# cmd.exe refuses a Linux working directory, and falls back to C:\Windows with a warning on every call.
cd /mnt/c
win_dir="$(cmd.exe /d /c echo %TEMP% | tr -d '\r')\\puppet-workstation-wintest"
dir=$(wslpath -u "$win_dir")

# runs a line in the copy, and keeps its exit code, which the WSL interop gives back
on_windows() {
  cmd.exe /d /c "cd /d ${win_dir} && $*"
}

if [[ "${1:-}" == "--remove" ]]; then
  cmd.exe /d /c "rmdir /s /q ${win_dir}" || true
  exit 0
fi
if [[ $# -eq 0 ]]; then
  echo "Usage: $0 --check | --remove | <command> [<argument>...]" >&2
  exit 2
fi

mkdir -p "$dir"
# copies the tracked and the new files, the ones a checkout would hold, over what an earlier run installed
git -C "$root" ls-files -co --exclude-standard | tar -C "$root" -cf - -T - | tar -C "$dir" -xf -
on_windows "set BUNDLE_PATH=.vendor\\bundle&& bundle install"

if [[ "$1" != "--check" ]]; then
  on_windows "set BUNDLE_PATH=.vendor\\bundle&& bundle exec $*"
  exit
fi

on_windows "set BUNDLE_PATH=.vendor\\bundle&& bundle exec rake fixtures:prep"
on_windows "set BUNDLE_PATH=.vendor\\bundle&& bundle exec rake spec:standalone"
failed=0
for run in first second; do
  code=0
  on_windows "set BUNDLE_PATH=.vendor\\bundle&& bundle exec puppet apply --detailed-exitcodes --color=false --modulepath spec\\fixtures\\modules examples\\init.pp" || code=$?
  if { [[ "$run" == first ]] && [[ "$code" != 0 && "$code" != 2 ]]; } || { [[ "$run" == second ]] && [[ "$code" != 0 ]]; }; then
    echo "run_on_windows: the ${run} run of examples/init.pp failed with the exit code ${code}" >&2
    failed=1
  fi
done
on_windows "set BUNDLE_PATH=.vendor\\bundle&& bundle exec puppet facts show workstation_sha256 --modulepath spec\\fixtures\\modules"
on_windows "%USERPROFILE%\\.local\\bin\\trivy.exe --version"
exit "$failed"
