# @summary creates the folder of the tools of the user
#
# Puppet installs the tools in the home of the user, so that it needs no root access.
#
# @param bin_dir
#   the folder of the tools, which must be on the PATH of the user
class workstation::profile::base (
  String[1] $bin_dir,
) {
  file { $bin_dir:
    ensure => directory,
  }
}
