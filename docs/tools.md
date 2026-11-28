# Tools

Puppet runs from the gems of the repository, so the machine needs no Puppet agent.
Only the installation of Ruby needs root access.

## Linux

Tool               | Use                                                | Installation
-------------------|----------------------------------------------------|-----------------------------------------------------------------------------------------
git                | Clones the repository and the modules of the tests | `sudo apt install git`
Ruby 3.2 or later  | Runs OpenVox, the checks and the tests             | `sudo apt install ruby ruby-dev libffi-dev g++ make`
Bundler 4.1.1      | Installs the gems of `Gemfile.lock`                | See [Bundler](#bundler)
Task               | Runs the tasks of `Taskfile.yml`                   | A release of [go-task/task](https://github.com/go-task/task/releases), in `~/.local/bin`
Docker and IstarCI | Run the CI on the machine before a push, optional  | [IstarCI](https://github.com/devpro/istarci)

`ruby-dev`, `libffi-dev`, `g++` and `make` build the native extensions of some gems.

## Bundler

Bundler is installed in the home of the user, from its gem, after a check of its SHA256:

```bash
cd "$(mktemp -d)"
curl -fsSLO https://rubygems.org/downloads/bundler-4.1.1.gem
curl -fsSL https://rubygems.org/api/v2/rubygems/bundler/versions/4.1.1.json | jq -r '.sha + "  bundler-4.1.1.gem"' | sha256sum --check
gem install --user-install --local --no-document bundler-4.1.1.gem
```

The folder that `ruby -e 'print Gem.user_dir'` gives, followed by `/bin`, must be on the `PATH`.

## Windows

Not supported yet.
