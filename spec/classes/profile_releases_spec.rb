# frozen_string_literal: true

require 'spec_helper'
require 'yaml'

# compiles each release of the data of the module, so that a wrong platform, URL or member fails before a run
MODULE_DATA = YAML.load_file(File.expand_path('../../data/common.yaml', __dir__)).freeze

%w[base security kubernetes cloud].each do |profile|
  describe "workstation::profile::#{profile}" do
    releases = MODULE_DATA.fetch("workstation::profile::#{profile}::releases")

    on_supported_os.each do |os, os_facts|
      context "on #{os}" do
        let(:windows) { os_facts[:os]['family'] == 'windows' }
        let(:home) { windows ? 'C:/Users/runner' : '/home/runner' }
        let(:facts) { os_facts.merge(user_home: home) }

        def binary(name)
          "#{home}/.local/bin/#{windows ? "#{name}.exe" : name}"
        end

        it { is_expected.to compile.with_all_deps }

        releases.each do |name, assets|
          it 'takes the version and the checksums from workstation::versions, workstation::checksums and workstation::binary_checksums' do
            version = MODULE_DATA['workstation::versions'].fetch(name)
            is_expected.to contain_workstation__pinned_release(name).with(
              version: version,
              assets: assets,
              checksums: MODULE_DATA['workstation::checksums'].fetch(name),
              binary_checksums: MODULE_DATA['workstation::binary_checksums'].fetch(name, {}),
            )
          end

          if assets.key?((os_facts[:os]['family'] == 'windows') ? 'windows-amd64' : 'linux-amd64')
            it("installs #{name} in the folder of the tools") { is_expected.to contain_file(binary(name)).with_ensure('file') }
          else
            it("installs no #{name}, without an asset") { is_expected.not_to contain_file(binary(name)) }
          end
        end
      end
    end
  end
end

describe 'workstation::role::developer' do
  let(:facts) { on_supported_os['ubuntu-24.04-x86_64'].merge(user_home: '/home/runner') }

  it { is_expected.to compile.with_all_deps }

  %w[base security kubernetes cloud].each do |profile|
    it { is_expected.to contain_class("workstation::profile::#{profile}") }
  end
end
