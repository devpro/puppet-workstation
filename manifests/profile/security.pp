# @summary installs the security scanners, each after a check of its signature
#
# Installs trivy in the folder of the tools, and leaves the copy of a package manager, such as /usr/bin/trivy, as it is.
#
# @param bin_dir
#   the folder of the tools of the user
# @param cache_dir
#   the folder of the downloads
# @param trivy_version
#   the version of trivy, which the data gives from workstation::versions
class workstation::profile::security (
  Stdlib::Absolutepath $bin_dir,
  Stdlib::Absolutepath $cache_dir,
  Workstation::Version $trivy_version,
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
}
