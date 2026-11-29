# @summary installs the security scanners, trivy after a check of its signature, and the others after a check of their sha256
#
# Installs the scanners in the folder of the tools, and leaves the copy of a package manager, such as /usr/bin/trivy, as it is.
#
# @param bin_dir
#   the folder of the tools of the user
# @param cache_dir
#   the folder of the downloads
# @param trivy_version
#   the version of trivy, which the data gives from workstation::versions
# @param releases
#   the asset of each platform of the other scanners to install, by name, such as grype and gitleaks
# @param versions
#   the version of each release, by name, which the data gives from workstation::versions
# @param checksums
#   the sha256 of the assets of each version of each release, which the data gives from workstation::checksums
class workstation::profile::security (
  Stdlib::Absolutepath $bin_dir,
  Stdlib::Absolutepath $cache_dir,
  Workstation::Version $trivy_version,
  Hash[String[1], Workstation::Release] $releases = {},
  Hash[String[1], Workstation::Version] $versions = {},
  Hash[String[1], Workstation::Checksums] $checksums = {},
) {
  $trivy_platform = $facts['os']['family'] ? {
    'windows' => 'windows-64bit.zip',
    default   => workstation::architecture() ? {
      'arm64' => 'Linux-ARM64.tar.gz',
      default => 'Linux-64bit.tar.gz',
    },
  }

  workstation::signed_release { 'trivy':
    version         => $trivy_version,
    url_template    => "https://github.com/aquasecurity/trivy/releases/download/v%{version}/trivy_%{version}_${trivy_platform}",
    identity_regexp => '^https://github\.com/aquasecurity/trivy/\.github/workflows/',
    oidc_issuer     => 'https://token.actions.githubusercontent.com',
    bin_dir         => $bin_dir,
    cache_dir       => $cache_dir,
  }

  $releases.each |$name, $assets| {
    workstation::pinned_release { $name:
      version   => $versions[$name],
      assets    => $assets,
      checksums => $checksums[$name],
      bin_dir   => $bin_dir,
      cache_dir => $cache_dir,
    }
  }
}
