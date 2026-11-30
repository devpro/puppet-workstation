# Tools

Puppet runs from the gems of the repository, so the machine needs no Puppet agent.
Only apt on Linux needs root access.

## Linux

Tool              | Use                                                | Installation
------------------|----------------------------------------------------|-----------------------------------------------------------------------------------------
git               | Clones the repository and the modules of the tests | `sudo apt install git`
tar               | Extracts the archive of a release                  | Installed with Ubuntu
unzip             | Extracts the zip file of a release                 | `sudo apt install unzip`, installed with Ubuntu Desktop
Ruby 3.2 or later | Runs OpenVox, the checks and the tests             | `sudo apt install ruby ruby-dev libffi-dev g++ make`
Bundler 4.1.1     | Installs the gems of `Gemfile.lock`                | `gem install --user-install bundler -v 4.1.1`
Task              | Runs the tasks of `Taskfile.yml`                   | A release of [go-task/task](https://github.com/go-task/task/releases), in `~/.local/bin`
Docker            | Runs the containers of the acceptance tests        | [Docker Engine](https://docs.docker.com/engine/install/ubuntu/)
IstarCI           | Runs the CI on the machine before a push, optional | [IstarCI](https://github.com/devpro/istarci)

`ruby-dev`, `libffi-dev`, `g++` and `make` build the native extensions of some gems.
The version of Bundler is the one under `BUNDLED WITH` in `Gemfile.lock`.

The user gem bin folder, `ruby -e 'puts Gem.bindir(Gem.user_dir)'`, and `~/.local/bin` must come before `/usr/bin` on the `PATH`, so that `bundle`, `task` and the tools of Puppet run before the copies of apt.

## Windows

Tool          | Use                                                | Installation
--------------|----------------------------------------------------|-----------------------------------------------------------------------------------
Git           | Clones the repository and the modules of the tests | `winget install --id Git.Git`
tar           | Extracts the archive of a release                  | Installed with Windows, in `C:\Windows\System32`
Ruby 3.2      | Runs OpenVox, the checks and the tests             | `winget install --id RubyInstallerTeam.RubyWithDevKit.3.2 --scope user`
Bundler 4.1.1 | Installs the gems of `Gemfile.lock`                | `gem install bundler -v 4.1.1`, in a new Command Prompt
Task          | Runs the tasks of `Taskfile.yml`                   | `winget install --id Task.Task`
libffi        | Builds fiddle, a gem that OpenVox needs            | `ridk exec bash -lc "pacman -S --needed --noconfirm mingw-w64-ucrt-x86_64-libffi"`

libffi is an MSYS2 package of the Ruby DevKit.
Without it, each `bundle install` asks pacman to install it in the folder of Ruby.
Install it one time, in a Command Prompt:

```bat
ridk exec bash -lc "pacman -S --needed --noconfirm mingw-w64-ucrt-x86_64-libffi"
```

The first login shell of MSYS2, `bash -l`, also makes the first setup of MSYS2 and the keyring that pacman needs, so the first run is longer.
pacman then checks the keys and the integrity of the package before the installation.

`%USERPROFILE%\.local\bin` must come first on the `Path` of the user, before the folders of winget, so that the tools of Puppet replace the copies of winget.
The window of the environment variables of the account, which `rundll32 sysdm.cpl,EditEnvironmentVariables` opens, adds it to `Path` and moves it up to the first place.

## Network

The tests download the modules of `.fixtures.yml` from the Puppet Forge.
The examples and the acceptance tests download the releases from GitHub, and the acceptance tests download the OpenVox agent and an image of Ubuntu.
