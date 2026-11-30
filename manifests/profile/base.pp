# @summary creates the folders of the tools and of the downloads of the user, and installs the tools that the module needs
#
# Puppet installs the tools in the home of the user, so that it needs no root access.
# Creates the parent folders too, because a new home can lack ~/.local or ~/.cache.
#
# @param bin_dir
#   the folder of the tools, which must come first on the PATH of the user
# @param cache_dir
#   the folder of the downloads
# @param releases
#   the asset of each platform of the releases to install, by name, such as task
# @param versions
#   the version of each release, by name, which the data gives from workstation::versions
# @param checksums
#   the sha256 of the assets of each version of each release, which the data gives from workstation::checksums
# @param binary_checksums
#   the sha256 of the binary in each archive, which the data gives from workstation::binary_checksums
class workstation::profile::base (
  Stdlib::Absolutepath $bin_dir,
  Stdlib::Absolutepath $cache_dir,
  Hash[String[1], Workstation::Release] $releases = {},
  Hash[String[1], Workstation::Version] $versions = {},
  Hash[String[1], Workstation::Checksums] $checksums = {},
  Hash[String[1], Workstation::Checksums] $binary_checksums = {},
) {
  file { unique([dirname($bin_dir), $bin_dir, dirname($cache_dir), $cache_dir]):
    ensure => directory,
  }

  $releases.each |$name, $assets| {
    workstation::pinned_release { $name:
      version          => $versions[$name],
      assets           => $assets,
      checksums        => $checksums[$name],
      binary_checksums => $binary_checksums[$name],
      bin_dir          => $bin_dir,
      cache_dir        => $cache_dir,
    }
  }
}
