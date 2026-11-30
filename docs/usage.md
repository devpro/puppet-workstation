# Usage

Any user installs the tools of a workstation with one clone, on Linux, on Windows, or on Windows with WSL, as the user and without root access.
chade then reads the module and the last run, writes the data of each system in its store, and gives the line of Puppet that applies it.

## Install

[The tools](tools.md) come first: git, Ruby, Bundler and Task.
The clone is the tag of a release, so that every file comes from one reviewed commit:

```bash
git clone --branch v<version> https://github.com/devpro/puppet-workstation.git
cd puppet-workstation
BUNDLE_WITHOUT=system_tests task install
```

On Windows, in the Command Prompt, run `set BUNDLE_WITHOUT=system_tests` before `task install`.
Without `BUNDLE_WITHOUT=system_tests`, `task install` also installs the acceptance gems for Docker.

`task install` puts everything in `.vendor`, a folder of the clone that git ignores:

- OpenVox 8 and the other gems in `.vendor/bundle`, each after a check of its sha256 in the `CHECKSUMS` of `Gemfile.lock`
- `.vendor/bin/puppet`, which runs OpenVox with these gems from any folder
- the modules of the Forge that `modules.lock.yaml` gives in `.vendor/modules`, each after a check of its sha256
- this module in `.vendor/modules`, from the package that `puppet-modulebuilder` makes

This is the most secure way, because the trust comes only from the sha256 of a reviewed commit, as for the tools that the module installs.
A package of OpenVox from apt needs root access and trusts the repository at install time.
`gem install` and `puppet module install` take the newest version that the server gives, and the dependencies that it gives.
A failure keeps the modules of the last install.

## Puppet for the user

`puppet` must be on the `PATH`, and Puppet must find the module, so that the line of chade runs, and chade finds the module:

```bash
echo 'export PATH="<clone>/.vendor/bin:$PATH"' >> ~/.profile
mkdir -p ~/.puppetlabs/etc/puppet
printf '[main]\nbasemodulepath = <clone>/.vendor/modules:$codedir/modules\n' >> ~/.puppetlabs/etc/puppet/puppet.conf
```

On Windows, in the Command Prompt, the file is `%USERPROFILE%\.puppetlabs\etc\puppet\puppet.conf`, and `;` separates the folders:

```bat
mkdir "%USERPROFILE%\.puppetlabs\etc\puppet"
(echo [main]& echo basemodulepath = <clone>\.vendor\modules;$codedir\modules) >> "%USERPROFILE%\.puppetlabs\etc\puppet\puppet.conf"
```

Add `<clone>\.vendor\bin` to the `Path` of the user with `rundll32 sysdm.cpl,EditEnvironmentVariables`.

`puppet config print modulepath` then gives `<clone>/.vendor/modules`.
`~/.local/bin` must also come first on the `PATH`, as [the tools](tools.md) say.

## Run

chade writes the data of a system in `<store>/<machine>/<system>/provisioning/puppet.yaml`, next to the `hiera.yaml` that reads it, and gives the two lines:

```bash
puppet apply --noop --hiera_config <store>/<machine>/<system>/provisioning/hiera.yaml -e 'include workstation'
puppet apply --hiera_config <store>/<machine>/<system>/provisioning/hiera.yaml -e 'include workstation'
```

The first line shows the changes, and the second does them.
Without `--hiera_config`, the run uses the data of the module, the role `workstation::role::base`.
A run as the user keeps the report at its default place, `~/.puppetlabs/opt/puppet/cache/state/last_run_report.yaml`, which chade reads.

The data of a system gives only the profiles and the versions that differ from the module:

```yaml
workstation::profiles: [base, security]
workstation::versions:
  trivy: "0.76.1"
  zizmor: "1.30.1"
```

`workstation::profiles` replaces the role, and the base profile always comes with it, because the other profiles install into its folders.
A tool takes only a version that the module knows, in `workstation::checksums` of `data/common.yaml`.
Another version fails before any download, with the versions that the module knows.

## Profiles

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

Each role also installs cosign, from a sha256 of the module, because `workstation::signed_release` runs it.
`workstation::role::base` gives the profiles base and security, and `workstation::role::developer` the four profiles.

## Facts

```bash
puppet facts show user_home workstation_sha256 --render-as json
```

`workstation_sha256` gives the `sha256` of gitleaks, trivy, zizmor and poutine for `~/.istarci/config.yml`, from the data of the module, with the `version` that the binary of `~/.local/bin` has.
A binary that no version of the module has shows as `untrusted`, with its sha256: this value never goes in `~/.istarci/config.yml`, and the next run replaces the binary.

## Windows with WSL

WSL and Windows are two systems.
Each has its clone, its `task install`, its `puppet.conf`, its data and its tools:

System  | Clone                                     | Tools
--------|-------------------------------------------|---------------------------
WSL     | In the home of WSL, for example `~/repos` | `~/.local/bin` of WSL
Windows | In `%USERPROFILE%`, not in `\\wsl$`       | `%USERPROFILE%\.local\bin`

A clone of WSL does not run on Windows, because the gems of `.vendor` are built for Linux.
The lines of chade for Windows name the store with its path for Windows, `\\wsl.localhost\<distribution>\...`.

## Development

`task noop` and `task apply` build the module again from the clone before each run, so a change of the code is in the next run, with the data of the module or `HIERA_CONFIG=<file>`.
With the `basemodulepath` above, `puppet apply` and chade also use the module of the last `task noop`, `task apply` or `task install`.

## From a release

Each version of `metadata.json` that goes to `main` becomes a GitHub release, with the package that `task build` makes, its sha256 and its Sigstore bundle.
The bundle signs the SLSA provenance of the package with the identity of the reusable workflow of github-workflow-parts, for the `main` branch of this repository:

```bash
version=<version>
package=devpro-workstation-${version}.tar.gz
curl -fsSLO "https://github.com/devpro/puppet-workstation/releases/download/v${version}/${package}"
curl -fsSLO "https://github.com/devpro/puppet-workstation/releases/download/v${version}/${package}.sigstore.json"
cosign verify-blob-attestation --bundle "${package}.sigstore.json" --type slsaprovenance1 \
  --certificate-identity-regexp '^https://github\.com/devpro/github-workflow-parts/\.github/workflows/reusable-puppet-publication\.yml@' \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  --certificate-github-workflow-repository devpro/puppet-workstation \
  --certificate-github-workflow-ref refs/heads/main \
  "${package}"
```

The package has no modules of the Forge and no gems, so the clone of the tag stays the way to install.

## Later

The module goes to the Forge, as `devpro-workstation`.
