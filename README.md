# puppet-workstation

[![CI](https://github.com/devpro/puppet-workstation/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/devpro/puppet-workstation/actions/workflows/ci.yml)
[![PKG](https://github.com/devpro/puppet-workstation/actions/workflows/pkg.yml/badge.svg?branch=main)](https://github.com/devpro/puppet-workstation/actions/workflows/pkg.yml)

> Puppet module that installs the tools of a workstation, as the user and without root access, on Ubuntu and on Windows.

Each tool comes from its official release, and installs only when its sha256 is the one of a reviewed commit of the module.

## Tools

Profile      | Tools
-------------|-----------------------------------------------------------------
`base`       | task, on Linux
`security`   | trivy, grype, osv-scanner, gitleaks, trufflehog, zizmor, poutine
`kubernetes` | kubectl, helm, k3d, flux, kubeseal, kubelogin, sops
`cloud`      | terraform, aztfexport

The default role, `workstation::role::base`, gives the profiles base and security, and `workstation::role::developer` gives the four profiles.
Each role also installs cosign.

## Installation

The module needs OpenVox 8 or 9, or Puppet Enterprise, and installs from the package of a [release](https://github.com/devpro/puppet-workstation/releases), as it is not on the Forge:

```bash
puppet module install --ignore-dependencies devpro-workstation-<version>.tar.gz
```

[The usage](docs/usage.md#install) gives each step, on Linux and on Windows: OpenVox, the dependencies with their sha256, and the check of the package with cosign.

## Quick start

```bash
puppet apply --noop -e 'include workstation'
puppet apply -e 'include workstation'
```

The first line shows the changes, and the second does them.
[The usage](docs/usage.md#run) gives the data of a machine, with its profiles and its versions.

## Documentation

- [Usage](docs/usage.md): the installation, the run, the facts, and Windows with WSL
- [Design](docs/design.md): the roles, the profiles, and the checks of each release
- [Reference](REFERENCE.md): the classes, the types and their parameters
- [Contributing](CONTRIBUTING.md): the tools, the tasks, the tests, and a new version of a tool
- [Backlog](docs/backlog.md)
