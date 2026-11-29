# puppet-workstation

Puppet module to manage a workstation, on Ubuntu and on Windows.
The CI applies the examples on Ubuntu 24.04 and on Windows Server 2025, and `task windows` runs the tasks on a Windows 11 desktop, from WSL.

## Design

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

A machine chooses its role in its data, or its profiles, which replace the role:

```yaml
workstation::role: workstation::role::developer
workstation::profiles: [base, security]
```

## A signed release

`workstation::signed_release` downloads the archive and its Sigstore bundle, checks the signature with the identity and the OIDC issuer it is given, then installs the binary in `~/.local/bin`.
A failure stops the next steps, and the binary that was there before stays.
A copy of a package manager, such as `/usr/bin/trivy`, does not change.

## A pinned release

`workstation::pinned_release` gets, for each platform, the URL of the asset and the path of the binary in the archive, from the releases of its profile.
Its sha256 comes from `workstation::checksums`, for the version of `workstation::versions`.
It downloads the asset, and installs the binary only when the sha256 of the asset is the one of the module.
A raw binary has no path in an archive, and goes directly into `~/.local/bin`.
A platform without an asset in the data gets no binary, for example poutine on Windows.

## Versions

`workstation::versions` gives the version of each tool, signed or pinned, and the data of a machine replaces only the versions it gives:

```yaml
workstation::versions:
  trivy: "0.76.1"
  zizmor: "1.30.1"
```

An upgrade is one line in the data, then a run, as [the usage](docs/usage.md) shows.
trivy takes any version, because cosign checks its signature at install time.
A pinned tool takes a version that `workstation::checksums` knows, so that its sha256 comes from a reviewed commit of the module, and never from the data of a machine.
[CONTRIBUTING.md](CONTRIBUTING.md) tells how to add a version.

## Facts

`workstation_sha256` gives the sha256 of each tool that IstarCI pins, gitleaks and trivy, for its `~/.istarci/config.yml`, and `task facts` shows it.

## Usage

[The usage](docs/usage.md): the installation and the tasks, on Linux, on Windows, and on Windows with WSL.

## Contributing

[CONTRIBUTING.md](CONTRIBUTING.md) and [the tools](docs/tools.md).
