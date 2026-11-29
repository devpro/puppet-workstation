# Usage

Any user installs the tools of a workstation with one clone and two tasks, on Linux, on Windows, or on Windows with WSL.
The same tasks work for chade, which gives the data of each machine.

## Install

[The tools](tools.md) come first: git, Ruby, Bundler and Task.

```bash
git clone https://github.com/devpro/puppet-workstation.git
cd puppet-workstation
task install
```

`task install` installs the gems of `Gemfile.lock`, and puts the modules in `.vendor/modules`, a folder of the clone that git ignores, next to the gems in `.vendor/bundle`:

- the modules of the Forge that `modules.lock.yaml` gives, each after a check of its sha256
- this module, from the package that `puppet-modulebuilder` makes, so that a run uses the files that the Forge would publish

The trust in a module comes from the sha256 of a reviewed commit, as for the gems and cosign, and not from the Forge at install time.
A failure keeps the modules of the last install.
A Rake task does these steps, so that they are the same on Linux and on Windows, without a link and without bash.
`spec/fixtures/modules` stays for the tests only, and a test checks that `.fixtures.yml` gives the versions of `modules.lock.yaml`.

## Run

```bash
task noop
task apply
```

`task noop` shows the changes, and `task apply` does them.
Each task makes the package of the module again, so a run after `git pull` uses the new code.

`HIERA_CONFIG` gives the data of the machine, which replaces the data of the module:

```bash
task apply HIERA_CONFIG=<store>/<machine>/hiera.yaml
```

Without `HIERA_CONFIG`, the run uses the data of the module, the role `workstation::role::base`.

## Facts

```bash
task facts
```

`task facts` shows the facts of the module, such as `workstation_sha256` for `~/.istarci/config.yml`.

## Windows with WSL

WSL and Windows are two machines.
Each has its clone, its `task install`, its data and its tools:

Machine | Clone                                     | Tools
--------|-------------------------------------------|---------------------------
WSL     | In the home of WSL, for example `~/repos` | `~/.local/bin` of WSL
Windows | In `%USERPROFILE%`, not in `\\wsl$`       | `%USERPROFILE%\.local\bin`

A clone of WSL does not run on Windows, because the gems of `.vendor` are built for Linux.

## For chade

chade gives the command, and does not run it:

```bash
task --dir <clone> noop HIERA_CONFIG=<store>/<machine>/hiera.yaml
```

chade reads the last report in `~/.puppetlabs`, so a run as the user keeps the folders of Puppet at their default place.

## Later

The module goes to the Forge, as `devpro-workstation`.
`puppet module install devpro-workstation` then replaces the clone, and `task install` stays for the contributors.
