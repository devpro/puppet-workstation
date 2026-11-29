# Tools

Puppet runs from the gems of the repository, so the machine needs no Puppet agent.
Only the installation of Ruby and Bundler needs root access, or an administrator.

## Linux

Tool              | Use                                                | Installation
------------------|----------------------------------------------------|-----------------------------------------------------------------------------------------
git               | Clones the repository and the modules of the tests | `sudo apt install git`
tar               | Extracts the archive of a release                  | Installed with Ubuntu
unzip             | Extracts the zip file of a release                 | `sudo apt install unzip`, installed with Ubuntu Desktop
Ruby 3.2 or later | Runs OpenVox, the checks and the tests             | `sudo apt install ruby ruby-dev libffi-dev g++ make`
Bundler 4.1.1     | Installs the gems of `Gemfile.lock`                | `sudo gem install bundler -v 4.1.1`
Task              | Runs the tasks of `Taskfile.yml`                   | A release of [go-task/task](https://github.com/go-task/task/releases), in `~/.local/bin`
Docker            | Runs the containers of the acceptance tests        | [Docker Engine](https://docs.docker.com/engine/install/ubuntu/)
IstarCI           | Runs the CI on the machine before a push, optional | [IstarCI](https://github.com/devpro/istarci)

`ruby-dev`, `libffi-dev`, `g++` and `make` build the native extensions of some gems.
The version of Bundler is the one under `BUNDLED WITH` in `Gemfile.lock`.

`~/.local/bin` must come before `/usr/bin` on the `PATH`, so that the tools of Puppet replace the copies of apt.
The `~/.profile` of Ubuntu adds it at the next login, when the folder exists.

## Windows

Tool          | Use                                                | Installation
--------------|----------------------------------------------------|-----------------------------------------------------------------------------------
Git           | Clones the repository and the modules of the tests | `winget install --id Git.Git`
tar           | Extracts the archive of a release                  | Installed with Windows, in `C:\Windows\System32`
Ruby 3.2      | Runs OpenVox, the checks and the tests             | `winget install RubyInstallerTeam.RubyWithDevKit.3.2`
Bundler 4.1.1 | Installs the gems of `Gemfile.lock`                | `gem install bundler -v 4.1.1`, in a new terminal
Task          | Runs the tasks of `Taskfile.yml`                   | `winget install --id Task.Task`
libffi        | Builds fiddle, a gem that OpenVox needs            | `ridk exec bash -lc 'pacman -S --needed --noconfirm mingw-w64-ucrt-x86_64-libffi'`

libffi is an MSYS2 package of the Ruby DevKit.
Without it, each `bundle install` asks pacman to install it in the folder of Ruby.
Install it one time, in a terminal of Windows:

```bat
ridk exec bash -lc 'pacman -S --needed --noconfirm mingw-w64-ucrt-x86_64-libffi'
```

The first login shell of MSYS2, `bash -l`, also makes the first setup of MSYS2 and the keyring that pacman needs, so the first run is longer.
pacman then checks the keys and the integrity of the package before the installation.

`%USERPROFILE%\.local\bin` must come first on the `Path` of the user, before the folders of winget, so that the tools of Puppet replace the copies of winget:

```powershell
[Environment]::SetEnvironmentVariable('Path', "$env:USERPROFILE\.local\bin;" + [Environment]::GetEnvironmentVariable('Path', 'User'), 'User')
```

## Network

The tests download the modules of `.fixtures.yml` from the Puppet Forge.
The examples and the acceptance tests download the releases from GitHub, and the acceptance tests download the OpenVox agent and an image of Ubuntu.
