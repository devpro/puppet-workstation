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
end
