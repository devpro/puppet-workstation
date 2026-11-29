# @summary gives the file name of a command on the platform of the node
#
# @param name
#   the name of the command, for example trivy
#
# @return [String[1]]
#   the name, with .exe on Windows, because Windows runs only a file with this extension
function workstation::executable(String[1] $name) >> String[1] {
  $facts['os']['family'] ? {
    'windows' => "${name}.exe",
    default   => $name,
  }
}
