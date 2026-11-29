#!/usr/bin/env bash
# Runs each manifest of test/failures, and passes only when each run fails with its expected line and leaves the binaries as they were.
# Installs trivy with examples/init.pp first, so that a binary is there to keep, and serves its release from the cache as local files.
# Runs as the user, on Linux amd64, from the folder of the module.
# Usage: test/check_failures.sh <expect_failure.sh of github-workflow-parts>

set -euo pipefail

if [ $# -ne 1 ]; then
  echo "Usage: $0 <expect_failure.sh of github-workflow-parts>" >&2
  exit 2
fi
expect_failure="$1"
bin_dir="${HOME}/.local/bin"
release="${HOME}/.cache/workstation/trivy/0.76.2"

bundle exec rake fixtures:prep
trap 'bundle exec rake fixtures:clean' EXIT
apply=(bundle exec puppet apply --detailed-exitcodes --color=false --modulepath spec/fixtures/modules)
"${apply[@]}" examples/init.pp || [ $? -eq 2 ]

files="$(mktemp -d)"
mkdir "${files}/release" "${files}/tampered" "${files}/fake"
cp "${release}/trivy_0.76.2_Linux-64bit.tar.gz" "${release}/trivy_0.76.2_Linux-64bit.tar.gz.sigstore.json" "${files}/release/"
# signs nothing new: the bundle of the release stays, next to another archive
cp "${release}/trivy_0.76.2_Linux-64bit.tar.gz.sigstore.json" "${files}/tampered/"
printf '#!/bin/sh\necho tampered\n' > "${files}/fake/trivy"
chmod +x "${files}/fake/trivy"
tar -czf "${files}/tampered/trivy_0.76.2_Linux-64bit.tar.gz" -C "${files}/fake" trivy

binaries_before="$(sha256sum "${bin_dir}/trivy" "${bin_dir}/cosign")"
cosign_sha256="$(sha256sum "${bin_dir}/cosign" | cut -d ' ' -f 1)"
zero_sha256="$(printf '0%.0s' {1..64})"
verify="Notice: /Stage[main]/Main/Workstation::Signed_release[trivy]/Exec[verify trivy 0.76.2]/returns: Error: failed to verify"
failed=0

# runs one case with a new cache, so that every step of the chain runs
check() {
  local name="$1" expected="$2" cache="$3"
  if FACTER_test_files_dir="$files" FACTER_test_cache_dir="$cache" "$expect_failure" "$expected" "${apply[@]}" "test/failures/${name}.pp" \
    && [ "$(sha256sum "${bin_dir}/trivy" "${bin_dir}/cosign")" = "$binaries_before" ]; then
    echo "${name}: failed as expected, and the binaries are unchanged"
  else
    echo "::error file=test/failures/${name}.pp::${name} did not fail as expected, or changed a binary"
    failed=1
  fi
}

check cosign_sha256 "Error: File written to disk did not match desired checksum; discarding changes ({sha256}${cosign_sha256} vs {sha256}${zero_sha256})" "$(mktemp -d)"
check signature "${verify} signature: could not verify message: invalid signature when validating ASN.1 encoded signature" "$(mktemp -d)"
check identity "${verify} certificate identity: no matching CertificateIdentity found, last error: expected SAN value to match regex \"^https://github\\.com/sigstore/\", got \"https://github.com/aquasecurity/trivy/.github/workflows/reusable-release.yaml@refs/tags/v0.76.2\"" "$(mktemp -d)"
check issuer "${verify} certificate identity: no matching CertificateIdentity found, last error: expected issuer value \"https://accounts.google.com\", got \"https://token.actions.githubusercontent.com\"" "$(mktemp -d)"
cache="$(mktemp -d)"
check download "Notice: /Stage[main]/Workstation::Profile::Security/Workstation::Signed_release[trivy]/Exec[verify trivy 0.0.0]: Dependency Archive[${cache}/trivy/0.0.0/trivy_0.0.0_Linux-64bit.tar.gz] has failures: true" "$cache"

exit "$failed"
