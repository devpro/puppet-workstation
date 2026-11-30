# @summary gives a command that succeeds only when a file has a sha256, for the unless parameter of an exec resource
#
# Gives the path and the sha256 as arguments of the shell on Linux, so that no value becomes code.
# Windows takes only a string, so the path goes into PowerShell between single quotes, and a path with a single quote is refused.
#
# @param path
#   the file to check
# @param sha256
#   the sha256 that the file must have
#
# @return [Variant[String[1], Array[String[1], 1]]]
#   the command, which exits with 0 only when the file exists and has the sha256
function workstation::sha256_check(
  Stdlib::Absolutepath $path,
  Pattern[/\A[0-9a-f]{64}\z/] $sha256,
) >> Variant[String[1], Array[String[1], 1]] {
  if $facts['os']['family'] == 'windows' {
    if $path =~ /'/ {
      fail("workstation cannot check the sha256 of ${path} on Windows")
    }
    workstation::command([
      "${facts['os']['windows']['system32']}\\WindowsPowerShell\\v1.0\\powershell.exe",
      '-NoProfile', '-NonInteractive', '-Command',
      "exit [int]((Get-FileHash -Algorithm SHA256 -LiteralPath '${path}').Hash -ne '${sha256}')",
    ])
  } else {
    ['/bin/sh', '-c', 'test "$(/usr/bin/sha256sum < "$1")" = "$2  -"', 'sh', $path, $sha256]
  }
}
