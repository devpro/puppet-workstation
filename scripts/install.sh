#!/usr/bin/env bash
# Installs or updates, as the user on Linux, the module devpro-workstation of one release and the modules of the Forge that it needs.
# Each archive goes to Puppet only after a check of its sha256: modules.lock.yaml of the same tag for the modules of the Forge,
# and the sha256 of the release for the package, with a check of its signature when cosign is on the PATH.
# scripts/install.rb does the same in the Command Prompt of Windows.
#
# Usage, with the version of the release in the address:
#   curl -fsSL https://raw.githubusercontent.com/devpro/puppet-workstation/v<version>/scripts/install.sh | bash
# WORKSTATION_SOURCE=<clone> takes the lock file and the package of task build from a clone, to test a release before it exists.
set -euo pipefail

# gives the release of this commit, which rake modules:bump keeps the same as metadata.json
version=0.1.2
repository=devpro/puppet-workstation
source="${WORKSTATION_SOURCE:-}"

fail() {
  echo "install: $*" >&2
  exit 1
}

# raises when the file is not the one of the sha256, so that Puppet never reads it
verify() {
  local file="$1" sha256="$2" origin="$3" actual
  actual=$(sha256sum "$file" | cut -d' ' -f1)
  [[ "$actual" == "$sha256" ]] || fail "$(basename "$file") has the sha256 $actual, and $origin gives $sha256"
}

download() {
  curl -fsSL --proto '=https' -o "$2" "$1" || fail "$1 does not answer"
}

command -v puppet >/dev/null || fail "puppet is not on the PATH, docs/usage.md gives the install of OpenVox"
if [[ -n "$source" ]]; then
  source=$(cd "$source" && pwd)
  version=$(sed -n 's/^ *"version": *"\([^"]*\)".*/\1/p' "$source/metadata.json")
fi
package="devpro-workstation-${version}.tar.gz"
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT

# reads the lock file of the same commit as the package
if [[ -n "$source" ]]; then
  cp "$source/modules.lock.yaml" "$dir/modules.lock.yaml"
else
  download "https://raw.githubusercontent.com/${repository}/v${version}/modules.lock.yaml" "$dir/modules.lock.yaml"
fi
# gives one line for each module, its name, its version and its sha256, from the form of modules.lock.yaml
locked=$(awk '/^  [^ ]+:$/ { name = $1; sub(":$", "", name) } /^    version:/ { version = $2 } /^    sha256:/ { print name, version, $2 }' "$dir/modules.lock.yaml")
[[ -n "$locked" ]] || fail "modules.lock.yaml gives no module"

# downloads and checks every module first, so that a failed check installs nothing
while read -r name module_version sha256; do
  file="$dir/${name}-${module_version}.tar.gz"
  download "https://forgeapi.puppet.com/v3/files/$(basename "$file")" "$file"
  verify "$file" "$sha256" modules.lock.yaml
done <<<"$locked"

if [[ -n "$source" ]]; then
  cp "$source/pkg/$package" "$source/pkg/$package.sha256" "$dir/"
else
  for suffix in '' .sha256 .sigstore.json; do
    download "https://github.com/${repository}/releases/download/v${version}/${package}${suffix}" "$dir/${package}${suffix}"
  done
fi
verify "$dir/$package" "$(cut -d' ' -f1 "$dir/$package.sha256")" "$package.sha256"

# checks the signature with cosign, which the first run of Puppet installs, so that each update after it is checked
if [[ -n "$source" ]]; then
  echo "$package comes from $source, and has no signature"
elif command -v cosign >/dev/null; then
  cosign verify-blob-attestation --bundle "$dir/$package.sigstore.json" --type slsaprovenance1 \
    --certificate-identity-regexp '^https://github\.com/devpro/github-workflow-parts/\.github/workflows/reusable-puppet-publication\.yml@' \
    --certificate-oidc-issuer https://token.actions.githubusercontent.com \
    --certificate-github-workflow-repository "$repository" \
    --certificate-github-workflow-ref refs/heads/main \
    "$dir/$package"
else
  echo "cosign is not on the PATH, so only the sha256 of $package is checked"
fi

# replaces each module with --force, so that the same command installs and updates
while read -r name module_version _; do
  puppet module install "$dir/${name}-${module_version}.tar.gz" --ignore-dependencies --force
done <<<"$locked"
puppet module install "$dir/$package" --ignore-dependencies --force
echo "devpro-workstation $version is installed"
