# Backlog

## Components to add

The inventory of an Ubuntu 24.04 WSL machine and of its Windows 11 host gives these components.
Each group names the profile that would manage it, and what stops it now.

### Tools of the user, with a pinned release

`workstation::pinned_release` can install them, after the step that each one gives:

- [govulncheck](https://pkg.go.dev/golang.org/x/vuln/cmd/govulncheck), which has no binary release, so it needs the Go toolchain first
- task on Windows, when the run does not replace `task.exe` while task runs it
- [IstarCI](https://github.com/devpro/istarci), a link to a clone now, when it has a release
- `docker-credential-rfcurated` in `/usr/local/bin`, when its source is known

### Toolchains, in a new runtimes profile

Go, Node.js and the .NET SDK are a folder, not a binary, and `~/.local/bin` gets a link to each command.
They need a type that extracts the full archive into `~/.local/share/<tool>/<version>`.
Node.js comes from nvm now, and the .NET SDK from apt and snap on Ubuntu, two copies, and from winget on Windows.

### Tools that update themselves, in a new ai profile

- Claude Code, in `~/.local/share/claude/versions` with a link in `~/.local/bin`
- [Google Antigravity](https://antigravity.google/), the IDE and the CLI `agy`, for example on Ubuntu: `curl -fsSL https://antigravity.google/cli/install.sh | bash`

A pinned version and the updater of the tool fight, so the profile must install a first version only, or turn the updater off.

### Configuration of the user

- `binary:` and `sha256:` of gitleaks, trivy, zizmor and poutine in `~/.istarci/config.yml`, from `workstation::binary_checksums`,
  because a new version of one of them makes these values stale, and IstarCI then refuses the tool
- in a new git profile, `core.autocrlf false` and `core.longpaths true` in `~/.gitconfig`, on Linux and on Windows
- in a new git profile, `%USERPROFILE%\.local\bin` first on the `Path` of the user, in `HKCU\Environment`, which [the usage](usage.md#windows) asks to set by hand

### Packages of the system, with root access or an administrator

The module runs as the user, so these need another run, with `sudo` or as an administrator, and a decision on that design:

- apt on Ubuntu: Docker Engine, the Azure CLI, the Google Cloud CLI, PowerShell, mongosh, Tailscale, Google Chrome, GitKraken, skopeo, age, jq, sqlite3, ImageMagick, apache2-utils, zip and unzip, from the repositories of `/etc/apt/sources.list.d`
- apt on Ubuntu, for a desktop over VNC: tigervnc-standalone-server, x11vnc, xvfb, novnc, websockify, openbox, xdotool, the xfonts and the gstreamer plugins
- apt on Ubuntu: qemu-user-static, which IstarCI needs for the arm64 jobs on amd64,
  because with `systemd=true` in `/etc/wsl.conf`, systemd-binfmt registers qemu-aarch64 with the F flag again after each restart of WSL
- snap on Ubuntu: microk8s, chromium
- winget on Windows, for development: Git, GitKraken, Visual Studio Code, Notepad++, Rider, WebStorm, Visual Studio Community,
  PowerShell, Node.js, Deno, the .NET SDK, Ruby with the DevKit, MongoDB Compass, SQL Server LocalDB,
  the ODBC Driver 17 for SQL Server, IIS Express and Web Deploy
- winget on Windows, for the desktop: 1Password, KeePass, 7-Zip, Sysinternals Suite, WinDirStat, WinMerge, FileZilla, PDF24, draw.io, Autodesk FBX Converter
- winget on Windows, for streaming: OBS Studio, FFmpeg, VLC, Insta360 Link Controller, Logitech G HUB, Logi Options+

A winget package of the user scope needs no administrator, but the Forge has no winget provider that Vox Pupuli maintains.
The drivers and the tools of Dell and Intel stay out of the module.

## Candidates

These tools are not on the machine of the inventory, but could be useful on a workstation.

- a new quality profile in the developer role: [shellcheck](https://github.com/koalaman/shellcheck/releases), [actionlint](https://github.com/rhysd/actionlint/releases) and [hadolint](https://github.com/hadolint/hadolint/releases)
- the base profile: [yq](https://github.com/mikefarah/yq/releases)
- the cloud profile: [tflint](https://github.com/terraform-linters/tflint/releases)
- the security profile: [opengrep](https://github.com/opengrep/opengrep/releases)
- a new media profile: [yt-dlp](https://github.com/yt-dlp/yt-dlp/releases), a raw binary with a signed `SHA2-256SUMS`
- the base profile on Windows: `docker.exe` and `dockerd.exe` from `https://download.docker.com/win/static/stable/x86_64/docker-<version>.zip`, which the Windows jobs of IstarCI need
- apt on Ubuntu: git-lfs, direnv, fzf, fd-find, bat, git-delta, btop, ncdu, tree

## Fixes

- `task apply` exits with 0 when a resource fails, because `puppet apply` without `--detailed-exitcodes` does, so a caller must read the log or the report.
