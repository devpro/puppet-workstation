# frozen_string_literal: true

require 'spec_helper'

describe 'workstation' do
  on_supported_os.each do |os, os_facts|
    context "on #{os}" do
      let(:facts) { os_facts.merge(user_home: '/home/runner') }

      it { is_expected.to compile.with_all_deps }
      it { is_expected.to contain_class('workstation::role::base') }
      it { is_expected.to contain_class('workstation::profile::base') }
      it { is_expected.to contain_file('/home/runner/.local/bin').with_ensure('directory') }
    end
  end
end
