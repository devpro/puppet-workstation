# @summary installs the tools of the infrastructure as code, such as terraform
#
# Leaves the copy of a package manager, such as /usr/bin/terraform, as it is.
#
# @param bin_dir
#   the folder of the tools of the user
# @param cache_dir
#   the folder of the downloads
# @param releases
#   the asset of each platform of the releases to install, by name
# @param versions
#   the version of each release, by name, which the data gives from workstation::versions
# @param checksums
#   the sha256 of the assets of each version of each release, which the data gives from workstation::checksums
# @param binary_checksums
#   the sha256 of the binary in each archive, which the data gives from workstation::binary_checksums
class workstation::profile::cloud (
  Stdlib::Absolutepath $bin_dir,
  Stdlib::Absolutepath $cache_dir,
  Hash[String[1], Workstation::Release] $releases = {},
  Hash[String[1], Workstation::Version] $versions = {},
  Hash[String[1], Workstation::Checksums] $checksums = {},
  Hash[String[1], Workstation::Checksums] $binary_checksums = {},
) {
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
