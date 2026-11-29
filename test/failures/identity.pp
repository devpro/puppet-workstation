# asks for another identity than the one of the certificate
workstation::signed_release { 'trivy':
  version         => '0.76.2',
  url_template    => "file://${facts['test_files_dir']}/release/trivy_%{version}_Linux-64bit.tar.gz",
  identity_regexp => '^https://github\.com/sigstore/',
  oidc_issuer     => 'https://token.actions.githubusercontent.com',
  bin_dir         => lookup('workstation::bin_dir'),
  cache_dir       => $facts['test_cache_dir'],
}
