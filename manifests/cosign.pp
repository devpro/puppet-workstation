# @summary installs cosign, which checks the signature of a release
#
# Puppet downloads the binary of cosign only when its sha256 is the one of the data.
# So the trust comes from a reviewed commit of the data, never from what GitHub serves at install time.
# A wrong sha256 fails the run, and leaves the binary that was there before.
#
# @param bin_dir
#   the folder of the tools of the user
# @param version
#   the version of cosign, without the v of its tag
# @param sha256
#   the sha256 of each binary of the release, by the name of the binary
class workstation::cosign (
  Stdlib::Absolutepath $bin_dir,
  Workstation::Version $version,
  Hash[String[1], Pattern[/\A[0-9a-f]{64}\z/], 1] $sha256,
) {
  $os = $facts['os']['family'] ? {
    'windows' => 'windows',
    default   => 'linux',
  }
  $asset = workstation::executable("cosign-${os}-${workstation::architecture()}")
  unless $asset in $sha256 {
    fail("workstation::cosign has no sha256 for ${asset}")
  }

  # gives the path to the type workstation::signed_release, which runs cosign
  $path = "${bin_dir}/${workstation::executable('cosign')}"
  $mode = $facts['os']['family'] ? {
    'windows' => undef,
    default   => '0755',
  }

  file { $path:
    ensure         => file,
    source         => "https://github.com/sigstore/cosign/releases/download/v${version}/${asset}",
    checksum       => 'sha256',
    checksum_value => $sha256[$asset],
    mode           => $mode,
  }
}
