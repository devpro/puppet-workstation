# frozen_string_literal: true

require 'spec_helper'

describe 'workstation::profile::base' do
  on_supported_os.each do |os, os_facts|
    context "on #{os}" do
      let(:home) { (os_facts[:os]['family'] == 'windows') ? 'C:/Users/runner' : '/home/runner' }
      let(:facts) { os_facts.merge(user_home: home) }
      let(:params) { { bin_dir: "#{home}/.local/bin", cache_dir: "#{home}/.cache/workstation" } }

      it { is_expected.to compile.with_all_deps }

      %w[.local .local/bin .cache .cache/workstation].each do |folder|
        it { is_expected.to contain_file("#{home}/#{folder}").with_ensure('directory') }
      end
    end
  end
end
