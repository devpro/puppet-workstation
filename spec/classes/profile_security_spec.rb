# frozen_string_literal: true

require 'spec_helper'
require 'yaml'

describe 'workstation::profile::security' do
  let(:data) { YAML.load_file(File.expand_path('../../data/common.yaml', __dir__)) }

  on_supported_os.each do |os, os_facts|
    context "on #{os}" do
      let(:home) { (os_facts[:os]['family'] == 'windows') ? 'C:/Users/runner' : '/home/runner' }
      let(:facts) { os_facts.merge(user_home: home) }

      it { is_expected.to compile.with_all_deps }

      it 'installs trivy after a check of the signature of its release workflow, and of the sha256 of the data' do
        is_expected.to contain_workstation__signed_release('trivy').with(
          version: '0.76.2',
          assets: data.fetch('workstation::profile::security::trivy_assets'),
          checksums: data.dig('workstation::checksums', 'trivy'),
          binary_checksums: data.dig('workstation::binary_checksums', 'trivy'),
          identity_regexp: '^https://github\.com/aquasecurity/trivy/\.github/workflows/',
          oidc_issuer: 'https://token.actions.githubusercontent.com',
          bin_dir: "#{home}/.local/bin",
          cache_dir: "#{home}/.cache/workstation",
        )
      end
    end
  end

  context 'on Linux arm64' do
    let(:facts) do
      os_facts = on_supported_os['ubuntu-24.04-x86_64']
      os_facts.merge(user_home: '/home/runner', os: os_facts[:os].merge('architecture' => 'arm64', 'hardware' => 'aarch64'))
    end

    it { is_expected.to contain_archive('/home/runner/.cache/workstation/trivy/0.76.2/trivy_0.76.2_Linux-ARM64.tar.gz') }
  end

  context 'with the version of a machine' do
    let(:facts) { on_supported_os['ubuntu-24.04-x86_64'].merge(user_home: '/home/runner') }
    let(:params) { { trivy_version: '0.76.1' } }

    it { is_expected.to contain_workstation__signed_release('trivy').with_version('0.76.1') }
  end
end
