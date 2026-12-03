#!/usr/bin/env bash
# Checks the module on native Windows, from WSL, with the Ruby, Bundler and tar of Windows, without opening a Windows terminal.
# The tracked and new files are copied under %TEMP%, because the gems of .vendor are built for Linux.
# HOME, USERPROFILE, APPDATA, LOCALAPPDATA, TEMP and TMP point into that folder, which the script removes on exit,
# so that Bundler, Puppet and the tools it installs write nothing in the profile of the user.
# Task comes from its release, after a check of its sha256, so that Windows needs no installation of Task.
# The check refuses to start when an msys2 package of a gem is missing, because RubyInstaller would install it with pacman, out of the folder.
# It also installs the package of the clone with scripts/install.rb, as a release does.
# After each step, it checks that the profile, the Ruby installation and C:\ProgramData are as they were.
# It then changes binaries in the cache and in the folder of the tools, and checks that the fact marks them, and that a run replaces them.
#
# Usage: scripts/check_windows.sh [--keep]
set -euo pipefail

task_version=v3.54.0
task_sha256=837f42f71899ea41d07a47acc81d4d6ea80cb41c68292345f915c656473efcb7
# lists the msys2 packages that the gems of Gemfile.lock name, libffi for fiddle, which openvox needs
msys2_packages=(mingw-w64-ucrt-x86_64-libffi)

root=$(cd "$(dirname "$0")/.." && pwd)
keep=false
while [[ $# -gt 0 ]]; do
  case "$1" in
    --keep) keep=true; shift ;;
    *) echo "check_windows: unknown argument $1" >&2; exit 2 ;;
  esac
done

command -v cmd.exe >/dev/null || { echo "check_windows: no cmd.exe, this runs on WSL only" >&2; exit 2; }
# cmd.exe refuses a Linux working directory, and falls back to C:\Windows with a warning on every call.
cd /mnt/c
win_temp=$(cmd.exe /d /c echo %TEMP% | tr -d '\r')
win_dir="$win_temp\\puppet-workstation-wintest"
dir=$(wslpath -u "$win_dir")
profile=$(wslpath -u "$(cmd.exe /d /c echo %USERPROFILE% | tr -d '\r')")
ruby_exe=$(cmd.exe /d /c where ruby 2>/dev/null | tr -d '\r' | head -1) || true
[[ -n "$ruby_exe" ]] || { echo "check_windows: no ruby on Windows, docs/tools.md gives its installation" >&2; exit 2; }
ruby_root=$(dirname "$(dirname "$(wslpath -u "$ruby_exe")")")

for package in "${msys2_packages[@]}"; do
  compgen -G "$ruby_root/msys64/var/lib/pacman/local/$package-[0-9]*" >/dev/null || {
    echo "check_windows: the msys2 package $package is missing, docs/tools.md gives its installation" >&2
    exit 2
  }
done

# gives the files that a run could change out of the folder, with their size and date, so that a change shows as a difference,
# and a folder without its date, because each start of the Ruby of Windows changes the date of its gems folder
watched=(
  "$profile/.puppetlabs" "$profile/.cache/workstation" "$profile/.local/bin" "$profile/.local/share/gem" "$profile/.bundle" "$profile/.gem"
  "$profile/AppData/Local/PuppetLabs" /mnt/c/ProgramData/PuppetLabs /mnt/c/ProgramData/gemrc
  "$ruby_root/lib/ruby/gems" "$ruby_root/msys64/var/log/pacman.log" "$ruby_root/msys64/var/lib/pacman/local"
)
snapshot() {
  local path
  for path in "${watched[@]}"; do
    if [[ -e "$path" ]]; then find "$path" -maxdepth 3 \( -type d -printf '%p/\n' \) -o -printf '%p %s %T@\n'; else echo "$path absent"; fi
  done | sort
}
before=$(snapshot)

cleanup() {
  if $keep; then echo "kept $win_dir"; else rm -rf "$dir"; fi
}
trap cleanup EXIT
trap 'exit 130' INT TERM
rm -rf "$dir"
mkdir -p "$dir/repo" "$dir/home/AppData/Roaming" "$dir/home/AppData/Local" "$dir/temp" "$dir/task"

curl -fsSLo "$dir/task.zip" "https://github.com/go-task/task/releases/download/$task_version/task_windows_amd64.zip"
echo "$task_sha256  $dir/task.zip" | sha256sum --check --status || { echo "check_windows: task.zip does not have the sha256 of $task_version" >&2; exit 1; }
unzip -q "$dir/task.zip" task.exe -d "$dir/task"

# copies the tracked and new files, the ones of a clone
git -C "$root" ls-files -co --exclude-standard | tar -C "$root" -cf - -T - | tar -C "$dir/repo" -xf -

# The WSL interop escapes quotes in a way cmd.exe does not read, so no line has any, %TEMP% holding no space.
win() {
  local home="$win_dir\\home"
  cmd.exe /d /c "cd /d $win_dir\\repo && set HOME=$home&& set USERPROFILE=$home&& set APPDATA=$home\\AppData\\Roaming&& set LOCALAPPDATA=$home\\AppData\\Local&& set TEMP=$win_dir\\temp&& set TMP=$win_dir\\temp&& set BUNDLE_WITHOUT=system_tests&& set PATH=$win_dir\\task;%PATH%&& $*" 2>&1 \
    | tr -d '\r' | sed 's/\x1b\[[0-9;]*m//g'
  return "${PIPESTATUS[0]}"
}

failures=0
# runs a check, then compares the files out of the folder with the last state, so that a change fails the step that made it
step() {
  local name="$1"; shift
  local out state
  if out=$("$@"); then
    state=$(snapshot)
    if [[ "$state" == "$before" ]]; then
      echo "ok   $name"
      return
    fi
    out="changed out of $win_dir:"$'\n'"$(diff <(echo "$before") <(echo "$state") || true)"
    before=$state
  fi
  echo "FAIL $name"
  echo "     ${out//$'\n'/$'\n'     }"
  failures=$((failures + 1))
}

# A line must match, so a command that prints an error with the exit code 0 still fails.
expect() {
  local pattern="$1"; shift
  local out
  out=$(win "$@") || { echo "$out"; return 1; }
  grep -qE -- "$pattern" <<<"$out" || { echo "$out"; echo "(expected /$pattern/)"; return 1; }
}

# No line may match, so that a second run shows a change or an error.
refuse() {
  local pattern="$1"; shift
  local out
  out=$(win "$@") || { echo "$out"; return 1; }
  ! grep -qE -- "$pattern" <<<"$out" || { echo "$out"; echo "(unexpected /$pattern/)"; return 1; }
}

win ruby --version
win bundle --version | sed 's/^/bundler /'
win task --version

step "task install" win task install
# pipes the script into ruby in the Command Prompt, as the line of docs/usage.md does, with the package of the clone instead of a release
step "install.rb, from the package of the clone" expect '^devpro-workstation [0-9.]+ is installed' "task build && set WORKSTATION_SOURCE=.&& type scripts\\install.rb | bundle exec ruby"
step "install.rb again, as an update" expect '^devpro-workstation [0-9.]+ is installed' "set WORKSTATION_SOURCE=.&& type scripts\\install.rb | bundle exec ruby"
step "task test" win task test
step "task noop" refuse '^(Error|Warning):' task noop
step "task apply" refuse '^(Error|Warning):' task apply
step "task apply again, without change" refuse '^(Notice: /|Error|Warning)' task apply
step "trivy.exe --version" expect '^Version: [0-9]+\.[0-9]+\.[0-9]+' "$win_dir\\home\\.local\\bin\\trivy.exe" --version
# runs a binary of a zip file and a raw binary, the two kinds of asset of a pinned release
step "gitleaks.exe version" expect '^[0-9]+\.[0-9]+\.[0-9]+' "$win_dir\\home\\.local\\bin\\gitleaks.exe" version
step "osv-scanner.exe --version" expect '^osv-scanner version: [0-9]+\.[0-9]+\.[0-9]+' "$win_dir\\home\\.local\\bin\\osv-scanner.exe" --version
step "task facts, gitleaks" expect '"gitleaks": \{' task facts
step "task facts, trivy" expect '"trivy": \{' task facts
step "task facts, no untrusted binary" refuse '"untrusted"' task facts

# writes another file over a binary of the cache and of the folder of the tools, for a pinned and a signed release
tamper() {
  local path
  for path in "$@"; do
    [[ -f "$path" ]] || { echo "no file $path"; return 1; }
    printf 'tampered\n' > "$path"
  done
}
cache="$dir/home/.cache/workstation"
step "change gitleaks.exe and trivy.exe in the cache and in .local\\bin" tamper \
  "$cache"/gitleaks/*/extract/gitleaks.exe "$cache"/trivy/*/extract/trivy.exe "$dir/home/.local/bin/gitleaks.exe" "$dir/home/.local/bin/trivy.exe"
step "task facts marks the changed binaries" expect '"untrusted"' task facts
step "task apply replaces the changed binaries" refuse '^(Error|Warning):' task apply
step "task apply again, without change" refuse '^(Notice: /|Error|Warning)' task apply
step "task facts, no untrusted binary after the run" refuse '"untrusted"' task facts
step "gitleaks.exe version, after the run" expect '^[0-9]+\.[0-9]+\.[0-9]+' "$win_dir\\home\\.local\\bin\\gitleaks.exe" version
step "trivy.exe --version, after the run" expect '^Version: [0-9]+\.[0-9]+\.[0-9]+' "$win_dir\\home\\.local\\bin\\trivy.exe" --version

if [[ $failures -gt 0 ]]; then
  echo "$failures check(s) failed"
  exit 1
fi
echo "every check passed"
