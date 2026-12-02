# Usage

The module installs the tools of a workstation as the user, without root access, on Linux, on Windows, and on Windows with WSL.

## Install

Each system installs, one time and as the user:

Component                            | Source           | Check
-------------------------------------|------------------|----------------------------------
OpenVox 8                            | RubyGems         | None
puppet-archive and puppetlabs-stdlib | The Forge        | The sha256 of `modules.lock.yaml`
devpro-workstation                   | A GitHub release | Its signature, with cosign

OpenVox 9, and Puppet Enterprise with Puppet 8, also run the module.
The module is not on the Forge, and each [release](https://github.com/devpro/puppet-workstation/releases) gives its package.
The packages of OpenVox, from apt or as an MSI, need root access or an administrator, so the gems of the user replace them.

### Linux

1. Ruby, the only step with root access, curl for the downloads, and unzip for the releases that are zip files, such as terraform:

   ```bash
   sudo apt install ruby ruby-dev libffi-dev g++ make curl unzip
   ```

2. OpenVox, with the commands of the gems of the user and `~/.local/bin` first on the `PATH`:

   ```bash
   gem install --user-install openvox -v '~> 8.0'
   bin="$(ruby -e 'puts Gem.bindir(Gem.user_dir)')"
   echo "export PATH=\"$bin:\$HOME/.local/bin:\$PATH\"" >> ~/.bashrc
   . ~/.bashrc
   ```

   OpenVox 9 takes `-v '~> 9.0'`.
   `~/.bashrc` and not `~/.profile`, because a shell that is not a login shell, such as the terminal of VS Code, does not read `~/.profile`.

3. The dependencies, after a check of their sha256:

   ```bash
   curl -fsSLO https://forgeapi.puppet.com/v3/files/puppet-archive-9.0.0.tar.gz
   curl -fsSLO https://forgeapi.puppet.com/v3/files/puppetlabs-stdlib-10.2.0.tar.gz
   echo "7c43711a76cbb2cb96a00a377ab4956e589c03aabca179cf0c419bf270cf3315  puppet-archive-9.0.0.tar.gz" | sha256sum -c -
   echo "97eb4fbe0df81b38f51956840fa7cc78a7b7205ac3801bf3be25cf80a6743907  puppetlabs-stdlib-10.2.0.tar.gz" | sha256sum -c -
   puppet module install --ignore-dependencies puppet-archive-9.0.0.tar.gz
   puppet module install --ignore-dependencies puppetlabs-stdlib-10.2.0.tar.gz
   ```

4. The package of the latest release, and its Sigstore bundle:

   ```bash
   version=$(curl -fsSL https://api.github.com/repos/devpro/puppet-workstation/releases/latest | sed -n 's/.*"tag_name": *"v\([^"]*\)".*/\1/p')
   package="devpro-workstation-${version}.tar.gz"
   curl -fsSLO "https://github.com/devpro/puppet-workstation/releases/download/v${version}/${package}"
   curl -fsSLO "https://github.com/devpro/puppet-workstation/releases/download/v${version}/${package}.sigstore.json"
   ```

5. The check of the package with [cosign](https://github.com/sigstore/cosign/releases), as Puppet does not check it:

   ```bash
   cosign verify-blob-attestation --bundle "${package}.sigstore.json" --type slsaprovenance1 \
     --certificate-identity-regexp '^https://github\.com/devpro/github-workflow-parts/\.github/workflows/reusable-puppet-publication\.yml@' \
     --certificate-oidc-issuer https://token.actions.githubusercontent.com \
     --certificate-github-workflow-repository devpro/puppet-workstation \
     --certificate-github-workflow-ref refs/heads/main \
     "${package}"
   ```

6. The module:

   ```bash
   puppet module install --ignore-dependencies "${package}"
   ```

### Windows

Each step is in the Command Prompt.

1. Ruby, for the user only, without an administrator, with its `bin` folder on the `Path` of the user:

   ```bat
   winget install --id RubyInstallerTeam.RubyWithDevKit.3.2 --scope user
   ```

2. OpenVox, in a new Command Prompt, so that the `Path` has Ruby:

   ```bat
   ridk exec bash -lc "pacman -S --needed --noconfirm mingw-w64-ucrt-x86_64-libffi"
   gem install openvox -v "~> 8.0"
   gem install ffi -v "~> 1.17"
   gem install minitar -v "~> 0.9"
   ```

   OpenVox 9 takes `-v "~> 9.0"`, and its gem installs ffi and minitar itself.

   Package   | Why
   ----------|------------------------------------------------------------------------------------------------
   libffi    | Builds fiddle, and the first run of `ridk` also sets up MSYS2, so it takes longer
   `openvox` | Puts `puppet.bat` in the `bin` folder of Ruby, which is on the `Path`, without `--user-install`
   `ffi`     | OpenVox loads it on Windows, but its gem for Windows does not depend on it
   `minitar` | `puppet module install` extracts a module with it on Windows, as it does not use `tar` there

3. `%USERPROFILE%\.local\bin` first on the `Path` of the user, so that the tools of Puppet run before the copies of winget:

   ```bat
   rundll32 sysdm.cpl,EditEnvironmentVariables
   ```

   The window adds it to `Path` and moves it up to the first place.

4. The dependencies, after a check of their sha256, as `find` fails when certutil gives another sha256:

   ```bat
   curl -fsSLO https://forgeapi.puppet.com/v3/files/puppet-archive-9.0.0.tar.gz
   curl -fsSLO https://forgeapi.puppet.com/v3/files/puppetlabs-stdlib-10.2.0.tar.gz
   certutil -hashfile puppet-archive-9.0.0.tar.gz SHA256 | find "7c43711a76cbb2cb96a00a377ab4956e589c03aabca179cf0c419bf270cf3315"
   certutil -hashfile puppetlabs-stdlib-10.2.0.tar.gz SHA256 | find "97eb4fbe0df81b38f51956840fa7cc78a7b7205ac3801bf3be25cf80a6743907"
   puppet module install --ignore-dependencies puppet-archive-9.0.0.tar.gz
   puppet module install --ignore-dependencies puppetlabs-stdlib-10.2.0.tar.gz
   ```

5. The package of the latest release, and its Sigstore bundle, with the tag `v<version>` from the address that GitHub gives for `releases/latest`:

   ```bat
   for /f %t in ('curl -fsSLo NUL -w "%{url_effective}" https://github.com/devpro/puppet-workstation/releases/latest') do set tag=%~nxt
   set version=%tag:~1%
   set package=devpro-workstation-%version%.tar.gz
   curl -fsSLO https://github.com/devpro/puppet-workstation/releases/download/%tag%/%package%
   curl -fsSLO https://github.com/devpro/puppet-workstation/releases/download/%tag%/%package%.sigstore.json
   ```

6. The check of the package with [cosign](https://github.com/sigstore/cosign/releases):

   ```bat
   cosign verify-blob-attestation --bundle %package%.sigstore.json --type slsaprovenance1 ^
     --certificate-identity-regexp "^https://github\.com/devpro/github-workflow-parts/\.github/workflows/reusable-puppet-publication\.yml@" ^
     --certificate-oidc-issuer https://token.actions.githubusercontent.com ^
     --certificate-github-workflow-repository devpro/puppet-workstation ^
     --certificate-github-workflow-ref refs/heads/main ^
     %package%
   ```

7. The module:

   ```bat
   puppet module install --ignore-dependencies %package%
   ```

### Windows with WSL

WSL and Windows are two systems: the steps of Linux in WSL, and the steps of Windows on Windows.
Each has its own Ruby, gems, modules, data and tools.
On Windows, a data file in WSL has its path for Windows, `\\wsl.localhost\<distribution>\...`.

### Check

On each system, in a new terminal:

```bash
puppet --version
puppet module list
```

The version is 8, and the list has `devpro-workstation`, `puppet-archive` and `puppetlabs-stdlib`, in `~/.puppetlabs/etc/code/modules`.

## Run

Without data, the run applies the role `workstation::role::base`:

```bash
puppet apply --noop -e 'include workstation'
puppet apply -e 'include workstation'
```

The first line shows the changes, and the second does them.

The data of a system gives only the profiles and the versions that differ from the module.

1. The data, in a folder of the system, for example `puppet.yaml`:

   ```yaml
   workstation::profiles: [base, security]
   workstation::versions:
     trivy: "0.76.1"
     zizmor: "1.30.1"
   ```

2. The `hiera.yaml` that reads it, in the same folder:

   ```yaml
   version: 5
   hierarchy:
     - name: Machine
       datadir: .
       path: puppet.yaml
   ```

3. The run, with this `hiera.yaml`:

   ```bash
   puppet apply --noop --hiera_config <folder>/hiera.yaml -e 'include workstation'
   puppet apply --hiera_config <folder>/hiera.yaml -e 'include workstation'
   ```

Puppet ignores a missing `--hiera_config` file without a warning, and then applies the role of the module.
A run as the user keeps the report at its default place, `~/.puppetlabs/opt/puppet/cache/state/last_run_report.yaml`.

`workstation::profiles` replaces the role, and the base profile always comes with it, because the other profiles install into its folders.
A tool takes only a version that the module knows, in `workstation::checksums` of `data/common.yaml`.
Another version fails before any download, with the versions that the module knows.
[The design](design.md) gives the profiles and their tools.

## Facts

```bash
puppet facts show user_home workstation_sha256 --render-as json
```

`workstation_sha256` gives the `sha256` of gitleaks, trivy, zizmor and poutine for `~/.istarci/config.yml`, from the data of the module, with the `version` that the binary of `~/.local/bin` has.
A binary that no version of the module has shows as `untrusted`, with its sha256: this value never goes in `~/.istarci/config.yml`, and the next run replaces the binary.

## Update

OpenVox, to the newest version 8:

```bash
gem install --user-install openvox -v '~> 8.0'
```

The module, to the latest release, with the steps 4 to 6 of Linux, or 5 to 7 of Windows, after:

```bash
puppet module uninstall devpro-workstation
```

When `modules.lock.yaml` of the new release changes a dependency, `puppet module uninstall` of that dependency comes after the module, then step 3 of Linux, or 4 of Windows, again.

## Later

The module goes to the Forge, as `devpro-workstation`.
