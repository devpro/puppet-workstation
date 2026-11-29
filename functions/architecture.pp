# @summary gives the processor architecture of the node, with the names that the releases use
#
# Reads os.hardware, because os.architecture has other names on Debian and on Windows.
#
# @return [Enum['amd64', 'arm64']]
#   amd64 or arm64
function workstation::architecture() >> Enum['amd64', 'arm64'] {
  $facts['os']['hardware'] ? {
    /\A(?i:x86_64|amd64|x64)\z/ => 'amd64',
    /\A(?i:aarch64|arm64)\z/    => 'arm64',
    default                     => fail("workstation supports no architecture ${facts['os']['hardware']}"),
  }
}
