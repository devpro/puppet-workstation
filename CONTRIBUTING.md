# Contributing

## Setup

[The tools](docs/tools.md) come first.
Then in a clone:

```bash
git clone https://github.com/devpro/puppet-workstation.git
cd puppet-workstation
task install
```

`task install` puts everything in `.vendor`, a folder of the clone that git ignores:

- OpenVox and the other gems in `.vendor/bundle`, each after a check of its sha256 in the `CHECKSUMS` of `Gemfile.lock`
- `.vendor/bin/puppet`, which runs OpenVox with these gems from any folder
- the modules of the Forge that `modules.lock.yaml` gives in `.vendor/modules`, each after a check of its sha256
- this module in `.vendor/modules`, from the package that `puppet-modulebuilder` makes

Without Docker, `BUNDLE_WITHOUT=system_tests task install` leaves out the gems of the acceptance tests, with `set BUNDLE_WITHOUT=system_tests` before it in the Command Prompt.

## Tasks

```bash
task install
task check
task acceptance
task noop
task apply
```

`task check` runs the checks of the CI, and `task acceptance` the acceptance tests.
`task noop` and `task apply` build the module again from the clone before each run, so a change of the code is in the next run, with the data of the module or `HIERA_CONFIG=<file>`.
`task` alone lists all the tasks.

## Run the clone with puppet apply

`puppet apply` runs the module of the clone when `puppet.conf` gives `.vendor/modules` first, with the module of the last `task noop`, `task apply` or `task install`:

```bash
mkdir -p ~/.puppetlabs/etc/puppet
printf '[main]\nbasemodulepath = <clone>/.vendor/modules:$codedir/modules\n' >> ~/.puppetlabs/etc/puppet/puppet.conf
```

On Windows, in the Command Prompt, `;` separates the folders:

```bat
mkdir "%USERPROFILE%\.puppetlabs\etc\puppet"
(echo [main]& echo basemodulepath = <clone>\.vendor\modules;$codedir\modules) >> "%USERPROFILE%\.puppetlabs\etc\puppet\puppet.conf"
```

`puppet config print modulepath` then gives `<clone>/.vendor/modules` first.
On Windows, the clone is a folder of Windows: with a folder of WSL, `\\wsl.localhost\...`, `puppet module list` shows the module, but Puppet does not load its facts, and the run fails on a `bin_dir` of `/.local/bin`.
A copy of `.vendor/modules` of the clone of WSL in a folder of Windows works, and the copy is made again after each change.

`task build` makes the same package as a release, in `pkg`, to test the install of a release before it exists, in a temporary `HOME`, and `USERPROFILE` on Windows.
`WORKSTATION_SOURCE` then gives the clone to the install scripts, which take `modules.lock.yaml` and the package of the clone instead of the ones of the release:

```bash
WORKSTATION_SOURCE=<clone> bash <clone>/scripts/install.sh
```

In the Command Prompt, `set WORKSTATION_SOURCE=<clone>` comes first, then `ruby <clone>\scripts\install.rb`.
`task windows` also runs the script on Windows, piped into `ruby` as the line of the usage does.

## Dependencies

A new module of the Forge goes in `metadata.json`, `.fixtures.yml` and `modules.lock.yaml`, with the sha256 of its archive, and the install script reads them from `modules.lock.yaml` of the tag of the release.
The sha256 of the archive that `https://forgeapi.puppet.com/v3/files/<owner>-<name>-<version>.tar.gz` gives must be the `file_sha256` of `https://forgeapi.puppet.com/v3/releases/<owner>-<name>-<version>`.

## Releases of the tools

A tool goes in `data/common.yaml`: its default version in `workstation::versions`, the asset of each platform in the `releases` of its profile, and the sha256 of each asset of each version in `workstation::checksums`.
A new version adds its sha256 in `workstation::checksums`, and keeps the older versions, so that a machine can stay on one of them.
An archive also gives the sha256 of its binary in `workstation::binary_checksums`, which `task binaries` prints for each archive that does not have it yet.
No project publishes the sha256 of a binary in an archive, so `task binaries` takes it from the archive, after a check of the sha256 of `workstation::checksums`.
The sha256 of an asset must be the same in three places:

- the `digest` that `https://api.github.com/repos/<owner>/<repo>/releases/tags/<tag>` gives for the asset, or the checksum file of a server other than GitHub
- the checksum file of the release
- the sha256 of the downloaded asset, at least for linux-amd64 and windows-amd64

When the project signs its checksum file or its assets, `cosign verify-blob` or `gpg --verify` must accept the signature before the sha256 goes in the data.
`task acceptance` and `task windows` then install the release on Linux and on Windows.

## Tests

Folder                           | Tests                                                                       | Task
---------------------------------|-----------------------------------------------------------------------------|------------------
`spec`, except `spec/acceptance` | The catalogs on Ubuntu and Windows with rspec-puppet, the facts, the types  | `task test`
`spec/acceptance`                | Real runs as a user without root access, with Beaker, in a Docker container | `task acceptance`
`examples`                       | Two runs of each example on Linux and Windows, the second with no change    | The CI

The acceptance tests apply the role two times, and change the version of trivy in the data of a machine and back.
They check that each failure stops the chain with its message, and keeps the binaries.
The failures are a wrong sha256 of cosign, an archive that its signature does not sign, another identity, another OIDC issuer, and a download that fails.
For a pinned release, they install an archive with the binary in a folder and a raw binary, from local files, then check that another sha256 stops each one.
They change an archive, the bundle, the binaries of the cache and of `~/.local/bin`, for trivy, zizmor and a local release, and check that a run replaces them, and that the fact marks them before.

The container of `spec/acceptance/nodesets/ubuntu2404-64.yml` has no systemd and no privileges, so `task acceptance` leaves the machine as it was, also on WSL.
A privileged container with systemd, the default of Beaker, replaces the entries of `/proc/sys/fs/binfmt_misc`, which removes the WSL interop.
`task acceptance` installs the agent of OpenVox 8, and `BEAKER_PUPPET_COLLECTION=openvox9 task acceptance` the agent of OpenVox 9, as the CI does for each one.
The gems of `Gemfile.lock` give OpenVox 9 to the other tests.
`task acceptance` removes its container and its image, and keeps `amd64/ubuntu:24.04`.
A run that stops before the end can leave them, which `docker ps -a --filter name=beaker` shows.

## Windows

`task windows` runs `scripts/check_windows.sh` from WSL, with the Ruby, Bundler and tar of Windows, before a push.
It copies the files of the clone under `%TEMP%`, downloads Task after a check of its sha256, and runs `task install`, `task test`, `task noop`, `task apply` two times, `trivy.exe`, `gitleaks.exe`, `osv-scanner.exe` and `task facts`.
It then changes `gitleaks.exe` and `trivy.exe` in the cache and in `.local\bin`, checks that `task facts` marks them, and that `task apply` replaces them.
`HOME`, `USERPROFILE`, `APPDATA`, `LOCALAPPDATA`, `TEMP` and `TMP` point into that folder, which the script removes at the end.
It stops before a run when libffi of [the tools](docs/tools.md) is missing, and fails when the profile, the folder of Ruby or `C:\ProgramData` changed.
The CI runs the same checks on Windows Server 2025, without the tasks.

## Release

`.github/workflows/pkg.yml` releases the version of `metadata.json` when a pull request goes to `main`, one time for each version.
A pull request that changes the package gives a new version in `metadata.json`, else no release comes from it.
`task dev:bump` sets the next patch version in `metadata.json`, in the two install scripts and in their lines in the README and the usage, so that the script of a tag installs the package of the same tag.
A new minor or major version is a change by hand of the same lines, which `spec/unit/install_line_spec.rb` checks.
[The install](docs/usage.md#modules) gives the checks of the script.

## Reference

`REFERENCE.md` comes from the comments of the code, with `task reference`, and `task check` fails when it is not up to date.
