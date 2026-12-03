# Usage

The module installs the tools of a workstation as the user, without root access, on Linux, on Windows, and on Windows with WSL.

## Install

Each system installs, one time and as the user:

Component                            | Source           | Check
-------------------------------------|------------------|---------------------------------------------------------
OpenVox 8                            | RubyGems         | None
puppet-archive and puppetlabs-stdlib | The Forge        | The sha256 of `modules.lock.yaml`
devpro-workstation                   | A GitHub release | The sha256 of the release, and its signature with cosign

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

### Windows with WSL

WSL and Windows are two systems: the steps of Linux in WSL, and the steps of Windows on Windows.
Each has its own Ruby, gems, modules, data and tools.
On Windows, a data file in WSL has its path for Windows, `\\wsl.localhost\<distribution>\...`.

### Modules

On each system, the script of the release installs the three modules.
On Linux, with bash:

```bash
curl -fsSL https://raw.githubusercontent.com/devpro/puppet-workstation/v0.1.2/scripts/install.sh | bash
```

On Windows, in the Command Prompt, with the Ruby of OpenVox:

```bat
curl -fsSL https://raw.githubusercontent.com/devpro/puppet-workstation/v0.1.2/scripts/install.rb | ruby
```

The tag in the address gives the version of the module, and the script of this tag:

1. Downloads puppet-archive and puppetlabs-stdlib from the Forge, and checks the sha256 that `modules.lock.yaml` of the tag gives.
2. Downloads the package of the release, and checks the sha256 of the release.
3. Checks the signature of the package with [cosign](https://github.com/sigstore/cosign), when cosign is on the `PATH`.
   The first run of Puppet installs cosign, so the script checks the signature of each update.
4. Installs each module with `puppet module install --force`, so that the same line also updates.

A module that fails a check stops the script before Puppet reads it.
`install.sh` runs the `puppet` of the `PATH`, and `install.rb` the `puppet` of the gem `openvox` of its Ruby, else the `puppet` of the `PATH`.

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

The modules, to a newer release, with [the line of the modules](#modules) and the tag of that release, for example on Linux:

```bash
curl -fsSL https://raw.githubusercontent.com/devpro/puppet-workstation/v<version>/scripts/install.sh | bash
```

The script replaces each module with `--force`, also a dependency that the new `modules.lock.yaml` changes, so no uninstall comes before it.
A dependency that the new `modules.lock.yaml` no longer gives stays, and `puppet module uninstall` removes it.

## Uninstall

The modules, the module first, as `puppet module uninstall` refuses a module that another one needs:

```bash
puppet module uninstall devpro-workstation
puppet module uninstall puppet-archive
puppet module uninstall puppetlabs-stdlib
```

The tools that Puppet installed stay, in `~/.local/bin` and their downloads in `~/.cache/workstation`, `%USERPROFILE%\.local\bin` and `%USERPROFILE%\.cache\workstation` on Windows, and a removal of these folders removes them.

## Later

The module goes to the Forge, as `devpro-workstation`.
