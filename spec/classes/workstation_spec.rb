# frozen_string_literal: true

require 'spec_helper'

describe 'workstation' do
  on_supported_os.each do |os, os_facts|
    context "on #{os}" do
      let(:home) { (os_facts[:os]['family'] == 'windows') ? 'C:/Users/runner' : '/home/runner' }
      let(:facts) { os_facts.merge(user_home: home) }

      it { is_expected.to compile.with_all_deps }
      it { is_expected.to contain_class('workstation::role::base') }
      it { is_expected.to contain_class('workstation::profile::base') }
      it { is_expected.to contain_class('workstation::profile::security') }
      it { is_expected.to contain_file("#{home}/.local/bin").with_ensure('directory') }
      it { is_expected.to contain_file("#{home}/.cache/workstation").with_ensure('directory') }
      it { is_expected.to contain_workstation__signed_release('trivy').with_version('0.76.2') }
    end
  end

  context 'with profiles' do
    let(:facts) { on_supported_os['ubuntu-24.04-x86_64'].merge(user_home: '/home/runner') }
    let(:params) { { profiles: ['kubernetes'] } }

    it { is_expected.to compile.with_all_deps }
    it { is_expected.to contain_class('workstation::profile::kubernetes') }
    it { is_expected.to contain_class('workstation::profile::base') }
    it { is_expected.not_to contain_class('workstation::role::base') }
    it { is_expected.not_to contain_class('workstation::profile::security') }
  end

  context 'with no profile' do
    let(:facts) { on_supported_os['ubuntu-24.04-x86_64'].merge(user_home: '/home/runner') }
    let(:params) { { profiles: [] } }

    it { is_expected.to contain_class('workstation::profile::base') }
    it { is_expected.not_to contain_class('workstation::role::base') }
  end

  context 'with a profile that the module does not have' do
    let(:facts) { on_supported_os['ubuntu-24.04-x86_64'].merge(user_home: '/home/runner') }
    let(:params) { { profiles: %w[base desktop] } }

    it { is_expected.to compile.and_raise_error(%r{workstation has no profile desktop}) }
  end

  context 'with a profile name that is not a class name' do
    let(:facts) { on_supported_os['ubuntu-24.04-x86_64'].merge(user_home: '/home/runner') }
    let(:params) { { profiles: ['../base'] } }

    it { is_expected.to compile.and_raise_error(%r{profiles}) }
  end
end
