# Contributing

## Tools

[Tools](docs/tools.md) lists the tools to install.

## Tasks

```bash
task install
task check
task noop
```

`task check` runs the checks of the CI.
The CI also applies `examples/init.pp` two times, and the second run must change nothing.

## Test a failure case

A failure case is a manifest of `test/failures`, which `test/check_failures.sh` applies with `test/expect_failure.sh` of [github-workflow-parts](https://github.com/devpro/github-workflow-parts).
A case passes only when the run fails with its expected line, and leaves `~/.local/bin/trivy` and `~/.local/bin/cosign` as they were.
`test/check_versions.sh` changes the version of trivy in the data of a machine, and back, one run each.
Both scripts change the tools of the user that runs them, as the CI does:

```bash
test/check_failures.sh <github-workflow-parts>/test/expect_failure.sh
test/check_versions.sh
```

## Test on Windows

`scripts/run_on_windows.sh --check` runs the tests and the example with the Ruby of Windows, from WSL.
`scripts/run_on_windows.sh --remove` deletes its copy of the working tree.
