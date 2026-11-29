# @summary installs the binary of a release archive, only after cosign accepts its signature
#
# The steps run in this order, and a failure stops the next ones, so that the binary that was there before stays:
#
# 1. downloads the archive and its Sigstore bundle into a folder of the cache, one for each version;
# 2. checks the signature of the archive with `cosign verify-blob`, for the identity and the OIDC issuer;
# 3. extracts the binary into the cache;
# 4. copies the binary into the folder of the tools.
#
# Steps 1 to 3 run one time for each version, so that a second run changes nothing.
# An upgrade is a new version: a new folder of the cache, and a new binary.
#
# @example
#   workstation::signed_release { 'trivy':
#     version         => '0.76.2',
#     url_template    => 'https://github.com/aquasecurity/trivy/releases/download/v%{version}/trivy_%{version}_Linux-64bit.tar.gz',
#     identity_regexp => '^https://github\.com/aquasecurity/trivy/\.github/workflows/',
#     oidc_issuer     => 'https://token.actions.githubusercontent.com',
#     bin_dir         => '/home/user/.local/bin',
#     cache_dir       => '/home/user/.cache/workstation',
#   }
#
# @param version
#   the version to install
# @param url_template
#   the URL of the archive, a .tar.gz or a .zip, where %{version} becomes the version
# @param identity_regexp
#   the regular expression that the identity of the certificate of the signature must match
# @param oidc_issuer
#   the OIDC issuer that the certificate of the signature must give
# @param bin_dir
#   the folder of the tools of the user
# @param cache_dir
#   the folder of the downloads, which has a folder for each release and version
# @param executable
#   the file of the binary, at the root of the archive and in the folder of the tools
# @param bundle_suffix
#   the suffix that gives the URL of the Sigstore bundle from the URL of the archive
define workstation::signed_release (
  Workstation::Version $version,
  Pattern[/\A(https|file):\/\/\S+\z/] $url_template,
  String[1] $identity_regexp,
  Stdlib::HTTPSUrl $oidc_issuer,
  Stdlib::Absolutepath $bin_dir,
  Stdlib::Absolutepath $cache_dir,
  Pattern[/\A[0-9A-Za-z][0-9A-Za-z._-]*\z/] $executable = workstation::executable($title),
  String[1] $bundle_suffix = '.sigstore.json',
) {
  include workstation::cosign

  $url = sprintf($url_template, { 'version' => $version })
  $release_dir = "${cache_dir}/${title}"
  $version_dir = "${release_dir}/${version}"
  $extract_dir = "${version_dir}/extract"
  $archive_path = "${version_dir}/${basename($url)}"
  $bundle_path = "${archive_path}${bundle_suffix}"
  $extracted = "${extract_dir}/${executable}"
  $windows = $facts['os']['family'] == 'windows'
  $mode = $windows ? {
    true    => undef,
    default => '0755',
  }
  # gives the extracted binary as a URI on Windows, because a path with a drive letter is not one
  $source = $windows ? {
    true    => "file:///${extracted}",
    default => $extracted,
  }
  # gives no source in a dry run before the extraction, because the source does not exist yet,
  # so that the dry run shows the binary that a run installs, and not an error
  $install_source = ($settings::noop and find_file($extracted) =~ Undef) ? {
    true    => undef,
    default => $source,
  }
  # uses the tar of Windows, which reads a zip file too
  $tar = $windows ? {
    true    => "${facts['os']['windows']['system32']}\\tar.exe",
    default => '/usr/bin/tar',
  }

  file { [$release_dir, $version_dir, $extract_dir]:
    ensure => directory,
  }

  # skips the downloads when the binary is extracted, so that a second run downloads nothing
  archive { $archive_path:
    source  => $url,
    creates => $extracted,
    cleanup => false,
    require => File[$version_dir],
  }
  archive { $bundle_path:
    source  => "${url}${bundle_suffix}",
    creates => $extracted,
    cleanup => false,
    require => File[$version_dir],
  }

  exec { "verify ${title} ${version}":
    command => workstation::command([
      $workstation::cosign::path, 'verify-blob',
      '--bundle', $bundle_path,
      '--certificate-identity-regexp', $identity_regexp,
      '--certificate-oidc-issuer', $oidc_issuer,
      $archive_path,
    ]),
    creates => $extracted,
    require => [Class['workstation::cosign'], Archive[$archive_path, $bundle_path]],
  }

  exec { "extract ${title} ${version}":
    command => workstation::command([$tar, '-xf', $archive_path, '-C', $extract_dir, $executable]),
    creates => $extracted,
    require => [Exec["verify ${title} ${version}"], File[$extract_dir]],
  }

  file { "${bin_dir}/${executable}":
    ensure   => file,
    source   => $install_source,
    checksum => 'sha256',
    mode     => $mode,
    require  => Exec["extract ${title} ${version}"],
  }
}
