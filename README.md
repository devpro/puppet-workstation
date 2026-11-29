# puppet-workstation

Puppet module to manage a workstation, on Ubuntu and on Windows.
The CI applies the examples on Ubuntu 24.04 and on Windows Server 2025, and `task windows` runs the tasks on a Windows 11 desktop, from WSL.

## Design

A machine has one role, `workstation::role`, given by its own Hiera data.
A role includes profiles, and a profile installs tools.
Puppet runs as the user, and installs the tools in the home of the user, without root access.

Level   | Name                             | Content
--------|----------------------------------|-----------------------------------------------------------------------------
Class   | `workstation`                    | Includes the role of `workstation::role`
Role    | `workstation::role::base`        | Includes the base and security profiles
Profile | `workstation::profile::base`     | Creates `~/.local/bin` and `~/.cache/workstation`
Profile | `workstation::profile::security` | Installs trivy
Class   | `workstation::cosign`            | Installs cosign, from a version and a sha256 in the data
Type    | `workstation::signed_release`    | Installs a release archive, after `cosign verify-blob` accepts its signature
Data    | `data/common.yaml`               | The default value of each parameter

## A signed release

`workstation::signed_release` downloads the archive and its Sigstore bundle, checks the signature with the identity and the OIDC issuer it is given, then installs the binary in `~/.local/bin`.
A failure stops the next steps, and the binary that was there before stays.
A copy of a package manager, such as `/usr/bin/trivy`, does not change.

## Versions

`workstation::versions` gives the version of each tool, and the data of a machine replaces only the versions it gives:

```yaml
workstation::versions:
  trivy: "0.76.2"
```

An upgrade is one line in the data, then `task apply`, as [the usage](docs/usage.md) shows.

## Facts

`workstation_sha256` gives the sha256 of each tool that IstarCI pins, for its `~/.istarci/config.yml`, and `task facts` shows it.

## Usage

[The usage](docs/usage.md): the installation and the tasks, on Linux, on Windows, and on Windows with WSL.

## Contributing

[CONTRIBUTING.md](CONTRIBUTING.md) and [the tools](docs/tools.md).
