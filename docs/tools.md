# Tools

Puppet runs from the gems of the repository, so the machine needs no Puppet agent.
Only the installation of Ruby and Bundler needs root access, or an administrator.

## Linux

Tool               | Use                                                | Installation
-------------------|----------------------------------------------------|-----------------------------------------------------------------------------------------
git                | Clones the repository and the modules of the tests | `sudo apt install git`
tar                | Extracts the archive of a release                  | Installed with Ubuntu
Ruby 3.2 or later  | Runs OpenVox, the checks and the tests             | `sudo apt install ruby ruby-dev libffi-dev g++ make`
Bundler 4.1.1      | Installs the gems of `Gemfile.lock`                | `sudo gem install bundler -v 4.1.1`
Task               | Runs the tasks of `Taskfile.yml`                   | A release of [go-task/task](https://github.com/go-task/task/releases), in `~/.local/bin`
Docker and IstarCI | Run the CI on the machine before a push, optional  | [IstarCI](https://github.com/devpro/istarci)

`ruby-dev`, `libffi-dev`, `g++` and `make` build the native extensions of some gems.
The version of Bundler is the one under `BUNDLED WITH` in `Gemfile.lock`.

`~/.local/bin` must come before `/usr/bin` on the `PATH`, so that the tools of Puppet replace the copies of apt.
The `~/.profile` of Ubuntu adds it at the next login, when the folder exists.

## Windows

Tool          | Use                                                | Installation
--------------|----------------------------------------------------|-----------------------------------------------------------------
Git           | Clones the repository and the modules of the tests | `winget install --id Git.Git`
tar           | Extracts the archive of a release                  | Installed with Windows, in `C:\Windows\System32`
Ruby 3.3      | Runs OpenVox, the checks and the tests             | `winget install --id RubyInstallerTeam.RubyWithDevKit.3.3`
Bundler 4.1.1 | Installs the gems of `Gemfile.lock`                | `gem install bundler -v 4.1.1`, in a new terminal

`%USERPROFILE%\.local\bin` must come first on the `Path` of the user, before the folders of winget, so that the tools of Puppet replace the copies of winget:

```powershell
[Environment]::SetEnvironmentVariable('Path', "$env:USERPROFILE\.local\bin;" + [Environment]::GetEnvironmentVariable('Path', 'User'), 'User')
```

## From WSL to Windows

`scripts/run_on_windows.sh --check` runs the tests and applies `examples/init.pp` with the Ruby of Windows, from WSL.
It needs the tools of Windows above, and runs in a copy of the working tree under `%TEMP%`.

## Network

The tests download the modules of `.fixtures.yml` from the Puppet Forge.
The examples and the tests of `test/` download the releases from GitHub.
