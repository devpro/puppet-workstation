# Backlog

## Components to add

The inventory of an Ubuntu 24.04 WSL machine and of its Windows 11 host gives these components.
Each group names the profile that would manage it, and what stops it now.

### Tools of the user, with a pinned release

`workstation::pinned_release` can install them now:

- [yt-dlp](https://github.com/yt-dlp/yt-dlp/releases), a raw binary with a signed `SHA2-256SUMS`, in a new media profile
- [instruqt](https://github.com/instruqt/cli/releases), in the cloud profile
- [tflint](https://github.com/terraform-linters/tflint/releases), in the cloud profile
- [opengrep](https://github.com/opengrep/opengrep/releases), in the security profile
- [govulncheck](https://pkg.go.dev/golang.org/x/vuln/cmd/govulncheck), which has no binary release, so it needs the Go toolchain first
- task on Windows, when the run does not replace `task.exe` while task runs it

### Toolchains, in a new runtimes profile

Go, Node.js and the .NET SDK are a folder, not a binary, and `~/.local/bin` gets a link to each command.
They need a type that extracts the full archive into `~/.local/share/<tool>/<version>`.
Node.js comes from nvm now, and the .NET SDK from snap on Ubuntu and from winget on Windows.

### Tools that update themselves, in a new ai profile

- Claude Code, in `~/.local/share/claude/versions` with a link in `~/.local/bin`
- [Google Antigravity](https://antigravity.google/), the IDE and the CLI `agy`, for example on Ubuntu: `curl -fsSL https://antigravity.google/cli/install.sh | bash`

A pinned version and the updater of the tool fight, so the profile must install a first version only, or turn the updater off.

### Configuration of the user, in a new git profile

- `core.autocrlf false` and `core.longpaths true` in `~/.gitconfig`, on Linux and on Windows
- `%USERPROFILE%\.local\bin` first on the `Path` of the user, in `HKCU\Environment`, which [docs/tools.md](tools.md) asks to set by hand

### Packages of the system, with root access or an administrator

The module runs as the user, so these need another run, with `sudo` or as an administrator, and a decision on that design:

- apt on Ubuntu: Docker Engine, the Azure CLI, the Google Cloud CLI, PowerShell, mongosh, Tailscale, Google Chrome, GitKraken, skopeo, age, jq, zip and unzip, from the repositories of `/etc/apt/sources.list.d`
- snap on Ubuntu: microk8s, chromium
- winget on Windows, for development: Git, GitKraken, Visual Studio Code, Notepad++, Rider, WebStorm, Visual Studio Community, PowerShell, Node.js, Deno, the .NET SDK, Ruby with the DevKit, MongoDB Compass
- winget on Windows, for the desktop: 1Password, KeePass, 7-Zip, Sysinternals Suite, WinDirStat, WinMerge, FileZilla, PDF24, draw.io
- winget on Windows, for streaming: OBS Studio, FFmpeg, VLC, Insta360 Link Controller, Logitech G HUB, Logi Options+

A winget package of the user scope needs no administrator, but the Forge has no winget provider that Vox Pupuli maintains.
The drivers and the tools of Dell and Intel stay out of the module.

## Fixes

- `task apply` exits with 0 when a resource fails, because `puppet apply` without `--detailed-exitcodes` does, so a caller such as chade must read the log or the report.

## Releases of the module

A merge to `main` publishes the package of the module as a GitHub release, with its Sigstore bundle, from a reusable workflow of [github-workflow-parts](https://github.com/devpro/github-workflow-parts).
The workflow is not there yet, so `.github/workflows/pkg.yml` calls it at `main` until a commit of github-workflow-parts gives it.
