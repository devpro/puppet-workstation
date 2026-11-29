# frozen_string_literal: true

require 'spec_helper'

describe 'workstation::profile::security' do
  let(:base_url) { 'https://github.com/aquasecurity/trivy/releases/download/v%{version}/trivy_%{version}' }

  on_supported_os.each do |os, os_facts|
    context "on #{os}" do
      let(:home) { (os_facts[:os]['family'] == 'windows') ? 'C:/Users/runner' : '/home/runner' }
      let(:facts) { os_facts.merge(user_home: home) }
      let(:platform) { (os_facts[:os]['family'] == 'windows') ? 'windows-64bit.zip' : 'Linux-64bit.tar.gz' }

      it { is_expected.to compile.with_all_deps }

      it 'installs trivy after a check of the signature of its release workflow' do
        is_expected.to contain_workstation__signed_release('trivy').with(
          version: '0.76.2',
          url_template: "#{base_url}_#{platform}",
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

    it { is_expected.to contain_workstation__signed_release('trivy').with_url_template("#{base_url}_Linux-ARM64.tar.gz") }
  end

  context 'with the version of a machine' do
    let(:facts) { on_supported_os['ubuntu-24.04-x86_64'].merge(user_home: '/home/runner') }
    let(:params) { { trivy_version: '0.76.1' } }

    it { is_expected.to contain_workstation__signed_release('trivy').with_version('0.76.1') }
  end
end
