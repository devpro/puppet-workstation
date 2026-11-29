#!/usr/bin/env bash
# Changes the version of trivy in the data of a machine, and back, and passes only when each change takes one run and the next run changes nothing.
# Gives the data of the machine with a Hiera configuration of its own, as the store of chade does.
# Runs as the user, from the folder of the module.

set -euo pipefail

machine="$(mktemp -d)"
cat > "${machine}/hiera.yaml" <<'YAML'
---
version: 5
hierarchy:
  - name: Machine
    datadir: .
    path: puppet.yaml
YAML
cat > "${machine}/puppet.yaml" <<'YAML'
---
workstation::versions:
  trivy: "0.76.1"
YAML

bundle exec rake fixtures:prep
trap 'bundle exec rake fixtures:clean' EXIT
failed=0

apply=(bundle exec puppet apply --detailed-exitcodes --color=false --modulepath spec/fixtures/modules)

# applies two times, and checks the version that the binary prints
check() {
  local expected="$1"
  shift
  local code=0 second=0
  "${apply[@]}" "$@" || code=$?
  "${apply[@]}" "$@" || second=$?
  local version
  version="$("${HOME}/.local/bin/trivy" --version | head -n 1)"
  if [ "$code" -eq 2 ] && [ "$second" -eq 0 ] && [ "$version" = "Version: ${expected}" ]; then
    echo "trivy ${expected}: installed in one run, and the second run changed nothing"
  else
    echo "::error::trivy ${expected}: exit codes ${code} and ${second}, and '${version}'"
    failed=1
  fi
}

"${apply[@]}" examples/init.pp || [ $? -eq 2 ]
check 0.76.1 --hiera_config "${machine}/hiera.yaml" examples/init.pp
check 0.76.2 examples/init.pp
exit "$failed"
