# @summary installs the binary of a release, only when the file of the release and its binary have the sha256 of the data
#
# The trust comes from the sha256 of a reviewed commit, so that what a server gives at install time decides nothing.
# Each run checks the archive, the extracted binary and the installed binary against their sha256,
# so that a file that changed on the disk is downloaded, extracted or copied again, and never installed.
# The sha256 are keyed by version, so that the data of a machine can choose any version that the module knows,
# and a version without its sha256 fails before any download.
# The steps run in this order, and a failure stops the next ones, so that the binary that was there before stays:
#
# 1. downloads the archive of the platform into a folder of the cache, one for each version, and checks its sha256;
# 2. extracts the binary into the cache, when the extracted binary does not have the sha256 of the binary;
# 3. copies the binary into the folder of the tools, only with the sha256 of the binary.
#
# A raw binary, an asset without a member, goes into the folder of the tools after the same check, without the cache.
# A release without an asset for the platform of the node installs nothing.
#
# @example
#   workstation::pinned_release { 'helm':
#     version          => '3.22.1',
#     assets           => {
#       'linux-amd64' => {
#         'url'    => 'https://get.helm.sh/helm-v{version}-linux-amd64.tar.gz',
#         'member' => 'linux-amd64/helm',
#       },
#     },
#     checksums        => {
#       '3.22.1' => { 'linux-amd64' => '896cf63684a42a723d61c980369d6e588330927deb13676ca0d85006dd6da0ea' },
#     },
#     binary_checksums => {
#       '3.22.1' => { 'linux-amd64' => '46aeab5e043f62d01f7c168823b392cabc1cea3807b67906296290483791be43' },
#     },
#     bin_dir          => '/home/user/.local/bin',
#     cache_dir        => '/home/user/.cache/workstation',
#   }
#
# @param version
#   the version to install
# @param assets
#   the file of each platform, with its URL, and the path of the binary in an archive
# @param checksums
#   the sha256 of the asset of each platform, by version
# @param binary_checksums
#   the sha256 of the binary in the archive of each platform, by version, which an archive needs
# @param bin_dir
#   the folder of the tools of the user
# @param cache_dir
#   the folder of the downloads, which has a folder for each release and version
# @param executable
#   the file of the binary in the folder of the tools
define workstation::pinned_release (
  Workstation::Version $version,
  Workstation::Release $assets,
  Stdlib::Absolutepath $bin_dir,
  Stdlib::Absolutepath $cache_dir,
  Pattern[/\A[0-9A-Za-z][0-9A-Za-z._-]*\z/] $executable = workstation::executable($title),
  Hash[Workstation::Version, Hash[Workstation::Platform, Pattern[/\A[0-9a-f]{64}\z/]]] $checksums = {},
  Hash[Workstation::Version, Hash[Workstation::Platform, Pattern[/\A[0-9a-f]{64}\z/]]] $binary_checksums = {},
) {
  $platform = workstation::platform()
  unless $platform in $assets {
    # tells why the tool is missing, without a change, so that a second run still changes nothing
    notice("workstation installs no ${title} on ${platform}, because its data gives no asset for it")
    return()
  }

  $asset = $assets[$platform]
  $sha256 = $checksums.dig($version, $platform)
  if $sha256 =~ Undef {
    fail(@("MESSAGE"/L))
      workstation has no sha256 of ${title} ${version} for ${platform} in workstation::checksums, \
      and knows the versions ${checksums.keys.sort.join(', ')}
      |-MESSAGE
  }
  $url = regsubst($asset['url'], '\{version\}', $version, 'G')
  $path = "${bin_dir}/${executable}"
  $windows = $facts['os']['family'] == 'windows'
  $mode = $windows ? {
    true    => undef,
    default => '0755',
  }

  if 'member' in $asset {
    $binary_sha256 = $binary_checksums.dig($version, $platform)
    if $binary_sha256 =~ Undef {
      fail(@("MESSAGE"/L))
        workstation has no sha256 of the binary of ${title} ${version} for ${platform} in workstation::binary_checksums, \
        and knows the versions ${binary_checksums.keys.sort.join(', ')}
        |-MESSAGE
    }
    $release_dir = "${cache_dir}/${title}"
    $version_dir = "${release_dir}/${version}"
    $extract_dir = "${version_dir}/extract"
    $archive_path = "${version_dir}/${basename($url)}"
    $extracted = "${extract_dir}/${asset['member']}"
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
    # uses the tar of Windows, which reads a zip file too, and unzip on Linux, because GNU tar reads no zip file
    $extract = $windows ? {
      true    => ["${facts['os']['windows']['system32']}\\tar.exe", '-xf', $archive_path, '-C', $extract_dir, $asset['member']],
      default => ($archive_path =~ /\.zip\z/) ? {
        true    => ['/usr/bin/unzip', '-o', '-q', $archive_path, $asset['member'], '-d', $extract_dir],
        default => ['/usr/bin/tar', '-xf', $archive_path, '-C', $extract_dir, $asset['member']],
      },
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
    # so that an extraction reads only the archive of the data, and a second run downloads nothing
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

    # extracts again when the extracted binary differs, so that a binary that changed in the cache is replaced
    exec { "extract ${title} ${version}":
      command => workstation::command($extract),
      unless  => [workstation::sha256_check($extracted, $binary_sha256)],
      require => [Archive[$archive_path], File[$extract_dir]],
    }

    # copies only the binary of the data, so that a binary that changed in the folder of the tools is replaced
    file { $path:
      ensure         => file,
      source         => $install_source,
      checksum       => 'sha256',
      checksum_value => $install_sha256,
      mode           => $mode,
      require        => Exec["extract ${title} ${version}"],
    }
  } else {
    # writes the download only when its sha256 is the one of the data, as for cosign
    file { $path:
      ensure         => file,
      source         => $url,
      checksum       => 'sha256',
      checksum_value => $sha256,
      mode           => $mode,
    }
  }
}
