# @summary gives the operating system and the processor architecture of the node, with the names of the release assets
#
# @return [Workstation::Platform]
#   for example linux-amd64 or windows-amd64
function workstation::platform() >> Workstation::Platform {
  $os = $facts['os']['family'] ? {
    'windows' => 'windows',
    default   => 'linux',
  }
  "${os}-${workstation::architecture()}"
}
