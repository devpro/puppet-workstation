# Design

## Roles and profiles

A machine has one role, `workstation::role`, given by its own Hiera data.
A role includes profiles, and a profile installs tools.
Puppet runs as the user, and installs the tools in the home of the user, without root access.

Level   | Name                               | Content
--------|------------------------------------|------------------------------------------------------------------------------
Class   | `workstation`                      | Includes the role of `workstation::role`
Role    | `workstation::role::base`          | Includes the base and security profiles
Role    | `workstation::role::developer`     | Includes the base, security, kubernetes and cloud profiles
Profile | `workstation::profile::base`       | Creates `~/.local/bin` and `~/.cache/workstation`, installs task on Linux
Profile | `workstation::profile::security`   | Installs trivy, grype, osv-scanner, gitleaks, trufflehog, zizmor and poutine
Profile | `workstation::profile::kubernetes` | Installs kubectl, helm, k3d, flux, kubeseal, kubelogin and sops
Profile | `workstation::profile::cloud`      | Installs terraform and aztfexport
Class   | `workstation::cosign`              | Installs cosign, from a version and a sha256 in the data
Type    | `workstation::signed_release`      | Installs a release archive, after `cosign verify-blob` accepts its signature
Type    | `workstation::pinned_release`      | Installs a release, after a check of the sha256 of its asset for the platform
Data    | `data/common.yaml`                 | The default value of each parameter

`workstation::profiles` replaces the role, and the base profile always comes with it, because the other profiles install into its folders.

## A signed release

`workstation::signed_release` downloads the archive and its Sigstore bundle, checks the sha256 of the archive, and the signature with the identity and the OIDC issuer it is given, then installs the binary in `~/.local/bin`.
A failure stops the next steps, and the binary that was there before stays.
A copy of a package manager, such as `/usr/bin/trivy`, does not change.

## A pinned release

`workstation::pinned_release` gets, for each platform, the URL of the asset and the path of the binary in the archive, from the releases of its profile.
It downloads the asset, and installs the binary only when the sha256 of the asset is the one of `workstation::checksums`.
A raw binary has no path in an archive, and goes directly into `~/.local/bin`.
A platform without an asset in the data gets no binary, for example poutine on Windows.

## Versions and sha256

`workstation::versions` gives the version of each tool, and `workstation::checksums` the sha256 of each archive of each version.
A tool takes only a version that `workstation::checksums` knows, so that its sha256 comes from a reviewed commit of the module, and never from the data of a machine.

`workstation::binary_checksums` gives the sha256 of the binary in each archive, from the archive of the official release.
Each run checks the archive, the binary of the cache and the binary of `~/.local/bin`.
A file that differs is downloaded, extracted or copied again, so that a binary that changed on the disk is never installed or kept.
On Linux, curl tries a failed download of an archive three more times, so that a single failure of the server does not stop the run.
The module asks for the curl provider of puppet-archive on Linux, so that a machine without curl stops with a clear error, and not with the options of curl given to wget.

## Checks of each tool

Profile      | Tool               | Type   | What the release signs, and the check before the sha256 goes in the module
-------------|--------------------|--------|------------------------------------------------------------------------------------------------------------------------------------------
`base`       | task               | pinned | A checksum file, not signed, Linux only
`security`   | trivy              | signed | A checksum file with a Sigstore bundle, checked, and a Sigstore bundle for each archive, that `cosign verify-blob` checks at install time
`security`   | grype              | pinned | A checksum file with a Sigstore bundle, checked
`security`   | osv-scanner        | pinned | A checksum file, not signed, and a SLSA provenance
`security`   | gitleaks           | pinned | A checksum file, not signed
`security`   | trufflehog         | pinned | A checksum file with a `.sig` and a certificate, checked
`security`   | zizmor             | pinned | No checksum file, the digest of GitHub only
`security`   | poutine            | pinned | A checksum file with a Sigstore bundle, checked, Linux only
`kubernetes` | kubectl            | pinned | A `.sha256`, a `.sig` and a certificate for each binary, checked
`kubernetes` | helm               | pinned | A `.sha256sum` and a GPG `.asc` for each archive, not checked
`kubernetes` | k3d                | pinned | A checksum file, not signed
`kubernetes` | flux               | pinned | A checksum file with a Sigstore bundle, or a `.sig` and a certificate before 2.10, checked
`kubernetes` | kubeseal           | pinned | A checksum file, and a `.sig` of each archive with the key `cosign.pub` of the release, checked
`kubernetes` | kubectl-oidc_login | pinned | A `.sha256` for each archive, not signed, from the release of kubelogin
`kubernetes` | sops               | pinned | A checksum file with a Sigstore bundle, checked
`cloud`      | terraform          | pinned | A `SHA256SUMS` with a GPG signature of HashiCorp, checked
`cloud`      | aztfexport         | pinned | A `SHA256SUMS` with a GPG `.sig`, not checked

cosign comes from a sha256 of the module, because `workstation::signed_release` runs it.
