# Tools

The tools to work on the module, from a clone.
A user of the module needs only [the install of the usage](usage.md#install).

## Linux

Tool              | Use
------------------|---------------------------------------------------
git               | Clones the repository and the modules of the tests
curl              | Downloads the archive of a release
unzip             | Extracts the zip file of a release
Ruby 3.2 or later | Runs OpenVox, the checks and the tests
Bundler 4.1.1     | Installs the gems of `Gemfile.lock`
Task              | Runs the tasks of `Taskfile.yml`
Docker            | Runs the containers of the acceptance tests
IstarCI           | Runs the CI on the machine before a push, optional

apt is the only step with root access:

```bash
sudo apt install git curl unzip ruby ruby-dev libffi-dev g++ make
```

`ruby-dev`, `libffi-dev`, `g++` and `make` build the native extensions of some gems.

Then as the user, with Task from a release of [go-task/task](https://github.com/go-task/task/releases) in `~/.local/bin`:

```bash
gem install --user-install bundler -v 4.1.1
bin="$(ruby -e 'puts Gem.bindir(Gem.user_dir)')"
echo "export PATH=\"$bin:\$HOME/.local/bin:\$PATH\"" >> ~/.bashrc
. ~/.bashrc
```

The version of Bundler is the one under `BUNDLED WITH` in `Gemfile.lock`.
The user gem bin folder and `~/.local/bin` come before `/usr/bin` on the `PATH`, so that `bundle`, `task` and the tools of Puppet run before the copies of apt.
`~/.bashrc` and not `~/.profile`, because a shell that is not a login shell, such as the terminal of VS Code, does not read `~/.profile`.
[Docker Engine](https://docs.docker.com/engine/install/ubuntu/) and [IstarCI](https://github.com/devpro/istarci) have their own installation.

## Windows

Tool          | Use
--------------|------------------------------------------------------------
Git           | Clones the repository and the modules of the tests
tar           | Extracts the archive of a release, in `C:\Windows\System32`
Ruby 3.2      | Runs OpenVox, the checks and the tests
Bundler 4.1.1 | Installs the gems of `Gemfile.lock`
Task          | Runs the tasks of `Taskfile.yml`
libffi        | Builds fiddle, a gem that OpenVox needs

In the Command Prompt:

```bat
winget install --id Git.Git
winget install --id RubyInstallerTeam.RubyWithDevKit.3.2 --scope user
winget install --id Task.Task
```

Then in a new Command Prompt, so that the `Path` has Git, Ruby and Task:

```bat
ridk exec bash -lc "pacman -S --needed --noconfirm mingw-w64-ucrt-x86_64-libffi"
gem install bundler -v 4.1.1
```

libffi is an MSYS2 package of the Ruby DevKit.
Without it, each `bundle install` asks pacman to install it in the folder of Ruby.
The first login shell of MSYS2, `bash -l`, also makes the first setup of MSYS2 and the keyring that pacman needs, so the first run is longer.
pacman then checks the keys and the integrity of the package before the installation.

`%USERPROFILE%\.local\bin` must come first on the `Path` of the user, before the folders of winget, so that the tools of Puppet replace the copies of winget.
The window of the environment variables of the account, which `rundll32 sysdm.cpl,EditEnvironmentVariables` opens, adds it to `Path` and moves it up to the first place.

## Network

The tests download the modules of `.fixtures.yml` from the Puppet Forge.
The examples and the acceptance tests download the releases from GitHub, and the acceptance tests download the OpenVox agent and an image of Ubuntu.
