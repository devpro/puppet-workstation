# @summary installs the security scanners, trivy after a check of its signature and of its sha256, and the others after a check of their sha256
#
# Installs the scanners in the folder of the tools, and leaves the copy of a package manager, such as /usr/bin/trivy, as it is.
#
# @param bin_dir
#   the folder of the tools of the user
# @param cache_dir
#   the folder of the downloads
# @param trivy_version
#   the version of trivy, which the data gives from workstation::versions
# @param trivy_assets
#   the archive of trivy for each platform
# @param releases
#   the asset of each platform of the other scanners to install, by name, such as grype and gitleaks
# @param versions
#   the version of each release, by name, which the data gives from workstation::versions
# @param checksums
#   the sha256 of the assets of each version of each release, which the data gives from workstation::checksums
# @param binary_checksums
#   the sha256 of the binary in each archive, which the data gives from workstation::binary_checksums
class workstation::profile::security (
  Stdlib::Absolutepath $bin_dir,
  Stdlib::Absolutepath $cache_dir,
  Workstation::Version $trivy_version,
  Workstation::Release $trivy_assets,
  Hash[String[1], Workstation::Release] $releases = {},
  Hash[String[1], Workstation::Version] $versions = {},
  Hash[String[1], Workstation::Checksums] $checksums = {},
  Hash[String[1], Workstation::Checksums] $binary_checksums = {},
) {
  workstation::signed_release { 'trivy':
    version          => $trivy_version,
    assets           => $trivy_assets,
    checksums        => $checksums.get('trivy', {}),
    binary_checksums => $binary_checksums.get('trivy', {}),
    identity_regexp  => '^https://github\.com/aquasecurity/trivy/\.github/workflows/',
    oidc_issuer      => 'https://token.actions.githubusercontent.com',
    bin_dir          => $bin_dir,
    cache_dir        => $cache_dir,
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
