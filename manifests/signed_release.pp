# @summary installs the binary of a release archive, only after cosign accepts its signature, and with the sha256 of the data
#
# The steps run in this order, and a failure stops the next ones, so that the binary that was there before stays:
#
# 1. downloads the archive and its Sigstore bundle into a folder of the cache, one for each version, and checks the sha256 of the archive;
# 2. checks the signature of the archive with `cosign verify-blob`, for the identity and the OIDC issuer;
# 3. extracts the binary into the cache;
# 4. copies the binary into the folder of the tools, only with the sha256 of the binary.
#
# Steps 2 and 3 run when the extracted binary does not have the sha256 of the binary,
# so that a second run changes nothing, and a binary that changed in the cache is replaced.
# The cached bundle is also removed and downloaded again before step 2, so that a bundle that changed in the cache is replaced.
# The sha256 come from a reviewed commit, as for workstation::pinned_release, so that the signature is a second check.
# An upgrade is a new version: a new folder of the cache, and a new binary.
#
# @example
#   workstation::signed_release { 'trivy':
#     version          => '0.76.2',
#     assets           => {
#       'linux-amd64' => {
#         'url'    => 'https://github.com/aquasecurity/trivy/releases/download/v{version}/trivy_{version}_Linux-64bit.tar.gz',
#         'member' => 'trivy',
#       },
#     },
#     checksums        => {
#       '0.76.2' => { 'linux-amd64' => 'bc0fc726e017b8927a62b2d3531d7a84ee01769daf5c99ed866dced54089fdbf' },
#     },
#     binary_checksums => {
#       '0.76.2' => { 'linux-amd64' => '6a972c69606c7b3ea4c6bdcc6fc9332ea9ad38381624310c1e85cc77345909f3' },
#     },
#     identity_regexp  => '^https://github\.com/aquasecurity/trivy/\.github/workflows/',
#     oidc_issuer      => 'https://token.actions.githubusercontent.com',
#     bin_dir          => '/home/user/.local/bin',
#     cache_dir        => '/home/user/.cache/workstation',
#   }
#
# @param version
#   the version to install
# @param assets
#   the archive of each platform, a .tar.gz on Linux and a .tar.gz or a .zip on Windows, with its URL, and the path of the binary in the archive
# @param checksums
#   the sha256 of the archive of each platform, by version
# @param binary_checksums
#   the sha256 of the binary in the archive of each platform, by version
# @param identity_regexp
#   the regular expression that the identity of the certificate of the signature must match
# @param oidc_issuer
#   the OIDC issuer that the certificate of the signature must give
# @param bin_dir
#   the folder of the tools of the user
# @param cache_dir
#   the folder of the downloads, which has a folder for each release and version
# @param executable
#   the file of the binary in the folder of the tools
# @param bundle_suffix
#   the suffix that gives the URL of the Sigstore bundle from the URL of the archive
define workstation::signed_release (
  Workstation::Version $version,
  Workstation::Release $assets,
  String[1] $identity_regexp,
  Stdlib::HTTPSUrl $oidc_issuer,
  Stdlib::Absolutepath $bin_dir,
  Stdlib::Absolutepath $cache_dir,
  Pattern[/\A[0-9A-Za-z][0-9A-Za-z._-]*\z/] $executable = workstation::executable($title),
  String[1] $bundle_suffix = '.sigstore.json',
  Hash[Workstation::Version, Hash[Workstation::Platform, Pattern[/\A[0-9a-f]{64}\z/]]] $checksums = {},
  Hash[Workstation::Version, Hash[Workstation::Platform, Pattern[/\A[0-9a-f]{64}\z/]]] $binary_checksums = {},
) {
  include workstation::cosign

  $platform = workstation::platform()
  $asset = $assets[$platform]
  if $asset =~ Undef or !('member' in $asset) {
    fail("workstation has no archive of ${title} for ${platform}")
  }
  $sha256 = $checksums.dig($version, $platform)
  $binary_sha256 = $binary_checksums.dig($version, $platform)
  if $sha256 =~ Undef or $binary_sha256 =~ Undef {
    fail(@("MESSAGE"/L))
      workstation has no sha256 of ${title} ${version} for ${platform} in workstation::checksums and workstation::binary_checksums, \
      and knows the versions ${checksums.keys.sort.join(', ')}
      |-MESSAGE
  }

  $url = regsubst($asset['url'], '\{version\}', $version, 'G')
  $release_dir = "${cache_dir}/${title}"
  $version_dir = "${release_dir}/${version}"
  $extract_dir = "${version_dir}/extract"
  $archive_path = "${version_dir}/${basename($url)}"
  $bundle_path = "${archive_path}${bundle_suffix}"
  $extracted = "${extract_dir}/${asset['member']}"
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
  $dry_run = $settings::noop and find_file($extracted) =~ Undef
  $install_source = $dry_run ? {
    true    => undef,
    default => $source,
  }
  # gives no sha256 without a source, because Puppet ignores it then with a warning
  $install_sha256 = $dry_run ? {
    true    => undef,
    default => $binary_sha256,
  }
  # uses the tar of Windows, which reads a zip file too
  $tar = $windows ? {
    true    => "${facts['os']['windows']['system32']}\\tar.exe",
    default => '/usr/bin/tar',
  }
  $extracted_check = [workstation::sha256_check($extracted, $binary_sha256)]
  if $windows and $bundle_path =~ /'/ {
    fail("workstation cannot remove ${bundle_path} on Windows")
  }
  $powershell = $windows ? {
    true    => "${facts['os']['windows']['system32']}\\WindowsPowerShell\\v1.0\\powershell.exe",
    default => undef,
  }
  $remove_bundle = $windows ? {
    true    => [$powershell, '-NoProfile', '-NonInteractive', '-Command', "Remove-Item -Force -LiteralPath '${bundle_path}'"],
    default => ['/usr/bin/rm', '-f', $bundle_path],
  }
  $bundle_present = $windows ? {
    true    => workstation::command([
      $powershell, '-NoProfile', '-NonInteractive', '-Command',
      "exit [int](-not (Test-Path -LiteralPath '${bundle_path}'))",
    ]),
    default => ['/usr/bin/test', '-e', $bundle_path],
  }

  # retries a download that fails on Linux, also on an HTTP status that curl does not see as temporary, such as the 618 of GitHub,
  # because a single failure of the server stops the install, and the Ruby download of archive on Windows ignores these options
  $download_options = ['--retry', '3', '--retry-all-errors']
  # takes curl on Linux, so that a missing curl stops the run with the error of the provider, and not with wget, which does not know the options of curl
  $provider = $windows ? {
    true    => undef,
    default => 'curl',
  }

  file { [$release_dir, $version_dir, $extract_dir]:
    ensure => directory,
  }

  # checks the kept archive on each run, and downloads it again when its sha256 differs,
  # so that the signature check reads only the archive of the data, and a second run downloads nothing
  archive { $archive_path:
    source           => $url,
    checksum         => $sha256,
    checksum_type    => 'sha256',
    checksum_verify  => true,
    cleanup          => false,
    download_options => $download_options,
    provider         => $provider,
    require          => File[$version_dir],
  }

  # removes the cached bundle before a check when the extracted binary differs, so that a corrupted bundle is downloaded again
  exec { "remove bundle ${title} ${version}":
    command => workstation::command($remove_bundle),
    onlyif  => [$bundle_present],
    unless  => $extracted_check,
    require => File[$version_dir],
  }

  archive { $bundle_path:
    source           => "${url}${bundle_suffix}",
    cleanup          => false,
    download_options => $download_options,
    provider         => $provider,
    require          => [File[$version_dir], Exec["remove bundle ${title} ${version}"]],
  }

  exec { "verify ${title} ${version}":
    command     => workstation::command([
      $workstation::cosign::path, 'verify-blob',
      '--bundle', $bundle_path,
      '--certificate-identity-regexp', $identity_regexp,
      '--certificate-oidc-issuer', $oidc_issuer,
      $archive_path,
    ]),
    # keeps the TUF metadata of Sigstore in the cache of the user, because Puppet removes HOME from the environment of an exec,
    # and cosign then uses /tmp/.sigstore, which another user of the machine can own or write
    environment => ["TUF_ROOT=${cache_dir}/sigstore"],
    unless      => $extracted_check,
    require     => [Class['workstation::cosign'], Archive[$archive_path, $bundle_path]],
  }

  exec { "extract ${title} ${version}":
    command => workstation::command([$tar, '-xf', $archive_path, '-C', $extract_dir, $asset['member']]),
    unless  => $extracted_check,
    require => [Exec["verify ${title} ${version}"], File[$extract_dir]],
  }

  # copies only the binary of the data, so that a binary that changed in the folder of the tools is replaced
  file { "${bin_dir}/${executable}":
    ensure         => file,
    source         => $install_source,
    checksum       => 'sha256',
    checksum_value => $install_sha256,
    mode           => $mode,
    require        => Exec["extract ${title} ${version}"],
  }
}
