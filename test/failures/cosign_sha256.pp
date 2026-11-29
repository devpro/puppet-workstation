# gives cosign a wrong sha256, so that cosign is not replaced and the release is not checked or installed
class { 'workstation::cosign':
  sha256 => {
    'cosign-linux-amd64' => '0000000000000000000000000000000000000000000000000000000000000000',
    'cosign-linux-arm64' => '0000000000000000000000000000000000000000000000000000000000000000',
  },
}
class { 'workstation::profile::security':
  cache_dir => $facts['test_cache_dir'],
}
