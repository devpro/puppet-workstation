# frozen_string_literal: true

require 'spec_helper_acceptance'

describe 'workstation::signed_release' do
  def bin_dir
    WorkstationAcceptance::BIN_DIR
  end

  # gives the cache of the first run of the role, which the failure cases copy
  def release
    "#{WorkstationAcceptance::HOME}/.cache/workstation/trivy/0.76.2"
  end

  # gives the files of the failure cases
  def files
    "#{WorkstationAcceptance::HOME}/files"
  end

  def archive
    'trivy_0.76.2_Linux-64bit.tar.gz'
  end

  context 'with the role of the data' do
    apt_trivy = nil

    before(:all) { apt_trivy = sha256_of('/usr/bin/trivy') }

    it 'applies as the user with no errors' do
      apply_as_user('include workstation')
    end

    it 'applies a second time without changes' do
      apply_as_user('include workstation', catch_changes: true)
    end

    it 'installs trivy at the version of the data' do
      expect(on_user("#{bin_dir}/trivy --version").stdout).to match(%r{^Version: 0\.76\.2$})
    end

    it 'installs cosign at the version of the data' do
      expect(on_user("#{bin_dir}/cosign version").output).to match(%r{^GitVersion:\s+v3\.1\.6$})
    end

    it 'gives in a fact the version and the sha256 of the data for each tool that IstarCI pins' do
      expected = %w[gitleaks trivy zizmor poutine].to_h do |tool|
        version = module_data.dig('workstation::versions', tool)
        [tool, { 'version' => version, 'sha256' => module_data.dig('workstation::binary_checksums', tool, version, 'linux-amd64') }]
      end
      expect(sha256_fact).to eq(expected)
    end

    it 'marks in the fact a binary that changed, then replaces it, the binary of the cache and the bundle, with the files of the data' do
      tools = { 'trivy' => '0.76.2', 'zizmor' => '1.33.1' }
      paths = tools.flat_map { |tool, version| ["#{WorkstationAcceptance::HOME}/.cache/workstation/#{tool}/#{version}/extract/#{tool}", "#{bin_dir}/#{tool}"] }
      on_user((paths + ["#{release}/#{archive}.sigstore.json"]).map { |path| "printf '#!/bin/sh\\necho tampered\\n' > #{path}" }.join(' && '))
      tampered = sha256_of("#{bin_dir}/zizmor")
      expect(sha256_fact.values_at('trivy', 'zizmor')).to eq([{ 'untrusted' => tampered }, { 'untrusted' => tampered }])
      apply_as_user('include workstation')
      apply_as_user('include workstation', catch_changes: true)
      reviewed = tools.flat_map { |tool, version| [module_data.dig('workstation::binary_checksums', tool, version, 'linux-amd64')] * 2 }
      expect(paths.map { |path| sha256_of(path) }).to eq(reviewed)
      expect(sha256_fact.dig('zizmor', 'version')).to eq('1.33.1')
    end

    it 'leaves the copy of apt' do
      expect(sha256_of('/usr/bin/trivy')).to eq(apt_trivy)
    end

    describe file("#{WorkstationAcceptance::BIN_DIR}/trivy") do
      it { is_expected.to be_file }
      it { is_expected.to be_owned_by WorkstationAcceptance::USER }
      it { is_expected.to be_mode 755 }
    end
  end

  context 'with a version in the data of the machine' do
    def machine
      "#{WorkstationAcceptance::HOME}/machine"
    end

    before(:all) do
      on_user("mkdir -p #{machine}")
      create_user_file("#{machine}/hiera.yaml", <<~YAML)
        ---
        version: 5
        hierarchy:
          - name: Machine
            datadir: .
            path: puppet.yaml
      YAML
      # gives the data that chade writes: the profiles, and a signed and a pinned version that the module knows
      create_user_file("#{machine}/puppet.yaml", <<~YAML)
        ---
        workstation::profiles: [base, security]
        workstation::versions:
          trivy: "0.76.1"
          zizmor: "1.30.1"
      YAML
    end

    it 'installs the versions of the machine in one run' do
      apply_as_user('include workstation', hiera_config: "#{machine}/hiera.yaml")
      apply_as_user('include workstation', hiera_config: "#{machine}/hiera.yaml", catch_changes: true)
      expect(on_user("#{bin_dir}/trivy --version").stdout).to match(%r{^Version: 0\.76\.1$})
      expect(on_user("#{bin_dir}/zizmor --version").stdout).to eq("zizmor 1.30.1\n")
    end

    it 'installs the versions of the module again in one run' do
      apply_as_user('include workstation')
      apply_as_user('include workstation', catch_changes: true)
      expect(on_user("#{bin_dir}/trivy --version").stdout).to match(%r{^Version: 0\.76\.2$})
      expect(on_user("#{bin_dir}/zizmor --version").stdout).to eq("zizmor 1.33.1\n")
    end

    it 'fails before any download with a pinned version that the module does not know, and keeps the binary' do
      create_user_file("#{machine}/unknown.yaml", <<~YAML)
        ---
        workstation::versions:
          zizmor: "9.9.9"
      YAML
      create_user_file("#{machine}/unknown-hiera.yaml", <<~YAML)
        ---
        version: 5
        hierarchy:
          - name: Machine
            datadir: .
            path: unknown.yaml
      YAML
      zizmor = sha256_of("#{bin_dir}/zizmor")
      result = apply_as_user('include workstation', hiera_config: "#{machine}/unknown-hiera.yaml", expect_failures: true)
      expect(result.output).to include('workstation has no sha256 of zizmor 9.9.9 for linux-amd64 in workstation::checksums, and knows the versions 1.30.1, 1.33.1')
      expect(on_user("test -e #{WorkstationAcceptance::HOME}/.cache/workstation/zizmor/9.9.9", acceptable_exit_codes: [1]).exit_code).to eq(1)
      expect(sha256_of("#{bin_dir}/zizmor")).to eq(zizmor)
    end
  end

  context 'when a step fails' do
    let(:verify) { 'Notice: /Stage[main]/Main/Workstation::Signed_release[trivy]/Exec[verify trivy 0.76.2]/returns: Error: failed to verify' }
    let(:identity) { '^https://github\.com/aquasecurity/trivy/\.github/workflows/' }
    let(:issuer) { 'https://token.actions.githubusercontent.com' }

    tampered_sha256 = nil

    # serves the release of the cache as local files, and next to its bundle an archive that the bundle does not sign
    before(:all) do
      on_user(<<~SHELL)
        set -e
        mkdir -p #{files}/release #{files}/tampered #{files}/fake
        cp #{release}/#{archive} #{release}/#{archive}.sigstore.json #{files}/release/
        cp #{release}/#{archive}.sigstore.json #{files}/tampered/
        printf '#!/bin/sh\\necho tampered\\n' > #{files}/fake/trivy
        chmod 755 #{files}/fake/trivy
        tar -czf #{files}/tampered/#{archive} -C #{files}/fake trivy
      SHELL
      tampered_sha256 = sha256_of("#{files}/tampered/#{archive}")
    end

    # applies a manifest that must fail with a new cache, so that every step of the chain runs
    def expect_failure(manifest, expected)
      binaries = on(default, "sha256sum #{bin_dir}/trivy #{bin_dir}/cosign").stdout
      cache = user_temp_dir
      result = apply_as_user(manifest, expect_failures: true, facts: { test_cache_dir: cache })
      expect(result.output.lines.map(&:chomp)).to include(format(expected, cache: cache))
      expect(on(default, "sha256sum #{bin_dir}/trivy #{bin_dir}/cosign").stdout).to eq(binaries)
      result
    end

    # gives a release that differs from the one of the profile only by its URL, the sha256 of its archive, its identity or its issuer
    def release_manifest(url, identity, issuer, sha256 = module_data.dig('workstation::checksums', 'trivy', '0.76.2', 'linux-amd64'))
      <<~PUPPET
        workstation::signed_release { 'trivy':
          version          => '0.76.2',
          assets           => { 'linux-amd64' => { 'url' => '#{url}', 'member' => 'trivy' } },
          checksums        => { '0.76.2' => { 'linux-amd64' => '#{sha256}' } },
          binary_checksums => lookup('workstation::binary_checksums')['trivy'],
          identity_regexp  => '#{identity}',
          oidc_issuer      => '#{issuer}',
          bin_dir          => lookup('workstation::bin_dir'),
          cache_dir        => $facts['test_cache_dir'],
        }
      PUPPET
    end

    it 'stops at cosign when its sha256 is not the one of the data, and keeps the binaries' do
      zero = '0' * 64
      manifest = <<~PUPPET
        class { 'workstation::cosign':
          sha256 => { 'cosign-linux-amd64' => '#{zero}', 'cosign-linux-arm64' => '#{zero}' },
        }
        class { 'workstation::profile::security':
          cache_dir => $facts['test_cache_dir'],
          releases  => {},
        }
      PUPPET
      cosign = sha256_of("#{bin_dir}/cosign")
      result = expect_failure(manifest, "Error: File written to disk did not match desired checksum; discarding changes ({sha256}#{cosign} vs {sha256}#{zero})")
      expect(result.output).to include('Exec[verify trivy 0.76.2]: Skipping because of failed dependencies')
    end

    it 'stops at the check when the signature does not sign the archive, and keeps the binaries' do
      expect_failure(release_manifest("file://#{files}/tampered/trivy_{version}_Linux-64bit.tar.gz", identity, issuer, tampered_sha256),
                     "#{verify} signature: could not verify message: invalid signature when validating ASN.1 encoded signature")
    end

    it 'stops at the check with another identity, and keeps the binaries' do
      expect_failure(release_manifest("file://#{files}/release/trivy_{version}_Linux-64bit.tar.gz", '^https://github\.com/sigstore/', issuer),
                     "#{verify} certificate identity: no matching CertificateIdentity found, last error: " \
                     'expected SAN value to match regex "^https://github\.com/sigstore/", ' \
                     'got "https://github.com/aquasecurity/trivy/.github/workflows/reusable-release.yaml@refs/tags/v0.76.2"')
    end

    it 'stops at the check with another OIDC issuer, and keeps the binaries' do
      expect_failure(release_manifest("file://#{files}/release/trivy_{version}_Linux-64bit.tar.gz", identity, 'https://accounts.google.com'),
                     "#{verify} certificate identity: no matching CertificateIdentity found, last error: " \
                     'expected issuer value "https://accounts.google.com", got "https://token.actions.githubusercontent.com"')
    end

    it 'stops at the download when it fails, and keeps the binaries' do
      zero = '0' * 64
      manifest = <<~PUPPET
        class { 'workstation::profile::security':
          cache_dir        => $facts['test_cache_dir'],
          trivy_version    => '0.0.0',
          checksums        => { 'trivy' => { '0.0.0' => { 'linux-amd64' => '#{zero}' } } },
          binary_checksums => { 'trivy' => { '0.0.0' => { 'linux-amd64' => '#{zero}' } } },
          releases         => {},
        }
      PUPPET
      expect_failure(manifest, 'Notice: /Stage[main]/Workstation::Profile::Security/Workstation::Signed_release[trivy]/Exec[verify trivy 0.0.0]: ' \
                               'Dependency Archive[%<cache>s/trivy/0.0.0/trivy_0.0.0_Linux-64bit.tar.gz] has failures: true')
    end
  end
end
