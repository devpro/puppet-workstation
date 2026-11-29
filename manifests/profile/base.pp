# @summary creates the folders of the tools and of the downloads of the user
#
# Puppet installs the tools in the home of the user, so that it needs no root access.
# Creates the parent folders too, because a new home can lack ~/.local or ~/.cache.
#
# @param bin_dir
#   the folder of the tools, which must come first on the PATH of the user
# @param cache_dir
#   the folder of the downloads
class workstation::profile::base (
  Stdlib::Absolutepath $bin_dir,
  Stdlib::Absolutepath $cache_dir,
) {
  file { unique([dirname($bin_dir), $bin_dir, dirname($cache_dir), $cache_dir]):
    ensure => directory,
  }
}
