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

## Tests

Folder                           | Tests                                                                       | Task
---------------------------------|-----------------------------------------------------------------------------|------------------
`spec`, except `spec/acceptance` | The catalogs on Ubuntu and Windows with rspec-puppet, the facts, the types  | `task test`
`spec/acceptance`                | Real runs as a user without root access, with Beaker, in a Docker container | `task acceptance`
`examples`                       | Two runs of each example, the second with no change                         | The CI

The acceptance tests apply the role two times, and change the version of trivy in the data of a machine and back.
They check that each failure stops the chain with its message, and keeps the binaries.
The failures are a wrong sha256 of cosign, an archive that its signature does not sign, another identity, another OIDC issuer, and a download that fails.

`task acceptance` must not run on WSL for now: the container of Beaker is privileged, and its systemd replaces the entries of `/proc/sys/fs/binfmt_misc`, which removes the WSL interop.
The acceptance tests run on GitHub, and IstarCI skips them.

## Reference

`REFERENCE.md` comes from the comments of the code, with `task reference`, and `task check` fails when it is not up to date.
