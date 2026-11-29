# asks for a version that GitHub does not have
class { 'workstation::profile::security':
  cache_dir     => $facts['test_cache_dir'],
  trivy_version => '0.0.0',
}
