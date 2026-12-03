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

The module needs OpenVox 8 or 9, or Puppet Enterprise, and installs from the package of a [release](https://github.com/devpro/puppet-workstation/releases), as it is not (yet) on the Forge.
The script of the release installs the module and its dependencies, after a check of each one, and the same line updates them.
On Linux:

```bash
curl -fsSL https://raw.githubusercontent.com/devpro/puppet-workstation/v0.1.2/scripts/install.sh | bash
```

On Windows, in the Command Prompt:

```bat
curl -fsSL https://raw.githubusercontent.com/devpro/puppet-workstation/v0.1.2/scripts/install.rb | ruby
```

[The usage](docs/usage.md#install) gives each step, on Linux and on Windows: Ruby, OpenVox, and the checks of the script.

## Quick start

```bash
puppet apply --noop -e 'include workstation'
puppet apply -e 'include workstation'
```

The first line shows the changes, and the second does them.
[The usage](docs/usage.md#run) gives the data of a machine, with its profiles and its versions.

## Documentation

- [Usage](docs/usage.md)
- [Design](docs/design.md)
- [Reference](REFERENCE.md)
- [Contributing](CONTRIBUTING.md)
- [Backlog](docs/backlog.md)
