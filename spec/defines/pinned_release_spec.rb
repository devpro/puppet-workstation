# frozen_string_literal: true

require 'spec_helper'

describe 'workstation::pinned_release' do
  def release
    "#{home}/.cache/workstation/helm/3.22.1"
  end

  def archive
    "#{release}/helm-v3.22.1-#{platform}.tar.gz"
  end

  def extracted
    "#{release}/extract/#{platform}/#{executable}"
  end

  def executable(platform = self.platform)
    platform.start_with?('windows') ? 'helm.exe' : 'helm'
  end

  def asset(platform, member: true)
    asset = { 'url' => "https://example.com/v{version}/helm-v{version}-#{platform}.tar.gz" }
    asset['member'] = "#{platform}/#{executable(platform)}" if member
    asset
  end

  let(:title) { 'helm' }
  let(:home) { '/home/runner' }
  let(:platform) { 'linux-amd64' }
  let(:params) do
    {
      version: '3.22.1',
      assets: %w[linux-amd64 linux-arm64 windows-amd64].to_h { |name| [name, asset(name)] },
      checksums: {
        '3.22.1' => { 'linux-amd64' => 'a' * 64, 'linux-arm64' => 'b' * 64, 'windows-amd64' => 'c' * 64 },
        '3.19.0' => { 'linux-amd64' => 'd' * 64 },
      },
      binary_checksums: {
        '3.22.1' => { 'linux-amd64' => 'e' * 64, 'linux-arm64' => 'f' * 64, 'windows-amd64' => '1' * 64 },
        '3.19.0' => { 'linux-amd64' => '2' * 64 },
      },
      bin_dir: "#{home}/.local/bin",
      cache_dir: "#{home}/.cache/workstation",
    }
  end

  context 'on Linux' do
    let(:facts) { on_supported_os['ubuntu-24.04-x86_64'].merge(user_home: home) }

    it { is_expected.to compile.with_all_deps }

    it 'downloads the archive of the platform once for each version, and checks its sha256 on each run' do
      is_expected.to contain_archive(archive).with(
        source: 'https://example.com/v3.22.1/helm-v3.22.1-linux-amd64.tar.gz',
        checksum: 'a' * 64,
        checksum_type: 'sha256',
        checksum_verify: true,
        creates: nil,
        cleanup: false,
        download_options: ['--retry', '3', '--retry-all-errors'],
        provider: 'curl',
      )
    end

    it 'extracts only the member, after the download, when the extracted binary does not have the sha256 of the data' do
      is_expected.to contain_exec('extract helm 3.22.1').with(
        command: ['/usr/bin/tar', '-xf', archive, '-C', "#{release}/extract", 'linux-amd64/helm'],
        unless: [['/bin/sh', '-c', 'test "$(/usr/bin/sha256sum < "$1")" = "$2  -"', 'sh', extracted, 'e' * 64]],
        creates: nil,
      ).that_requires("Archive[#{archive}]")
    end

    it 'installs the binary only after the extraction, and only with the sha256 of the data' do
      is_expected.to contain_file("#{home}/.local/bin/helm").with(
        ensure: 'file', source: extracted, checksum: 'sha256', checksum_value: 'e' * 64, mode: '0755',
      ).that_requires('Exec[extract helm 3.22.1]')
    end
  end

  context 'on Linux arm64' do
    let(:platform) { 'linux-arm64' }
    let(:facts) do
      os_facts = on_supported_os['ubuntu-24.04-x86_64']
      os_facts.merge(user_home: home, os: os_facts[:os].merge('architecture' => 'arm64', 'hardware' => 'aarch64'))
    end

    it { is_expected.to contain_archive(archive).with_checksum('b' * 64) }
  end

  context 'on Windows' do
    let(:facts) { on_supported_os['windows-11-x86_64'].merge(user_home: home) }
    let(:home) { 'C:/Users/runner' }
    let(:platform) { 'windows-amd64' }

    it { is_expected.to compile.with_all_deps }

    it 'extracts the exe with the tar of Windows' do
      is_expected.to contain_exec('extract helm 3.22.1').with_command(
        "\"C:\\WINDOWS\\system32\\tar.exe\" \"-xf\" \"#{archive}\" \"-C\" \"#{release}/extract\" \"windows-amd64/helm.exe\"",
      )
    end

    it { is_expected.to contain_file("#{home}/.local/bin/helm.exe").with(source: "file:///#{extracted}", checksum_value: '1' * 64, mode: nil) }

    it 'keeps the default provider of archive, which downloads with Ruby' do
      is_expected.to contain_archive(archive).with_provider(nil)
    end
  end

  context 'with a zip file on Linux' do
    let(:facts) { on_supported_os['ubuntu-24.04-x86_64'].merge(user_home: home) }
    let(:params) { super().merge(assets: { 'linux-amd64' => asset('linux-amd64').merge('url' => 'https://example.com/helm.zip') }) }

    it 'extracts the member with unzip, because GNU tar reads no zip file' do
      is_expected.to contain_exec('extract helm 3.22.1').with_command(
        ['/usr/bin/unzip', '-o', '-q', "#{release}/helm.zip", 'linux-amd64/helm', '-d', "#{release}/extract"],
      )
    end
  end

  context 'with a raw binary' do
    let(:facts) { on_supported_os['ubuntu-24.04-x86_64'].merge(user_home: home) }
    let(:params) { super().merge(assets: { 'linux-amd64' => asset('linux-amd64', member: false) }) }

    it 'writes the download only with the sha256 of the data, without the cache' do
      is_expected.to contain_file("#{home}/.local/bin/helm").with(
        ensure: 'file',
        source: 'https://example.com/v3.22.1/helm-v3.22.1-linux-amd64.tar.gz',
        checksum: 'sha256',
        checksum_value: 'a' * 64,
        mode: '0755',
      )
      is_expected.not_to contain_archive(archive)
      is_expected.not_to contain_file(release)
    end
  end

  context 'without an asset for the platform' do
    let(:facts) { on_supported_os['windows-11-x86_64'].merge(user_home: 'C:/Users/runner') }
    let(:params) { super().merge(assets: { 'linux-amd64' => asset('linux-amd64') }, version: '9.9.9') }

    it { is_expected.to compile.with_all_deps }
    it { is_expected.to have_file_resource_count(0) }
    it { is_expected.to have_exec_resource_count(0) }
  end

  # gives each dry run a home of its own, because rspec-puppet caches a catalog by its facts and parameters, and not by the settings
  context 'in a dry run before the extraction' do
    let(:facts) { on_supported_os['ubuntu-24.04-x86_64'].merge(user_home: home) }
    let(:home) { '/home/dry-run' }

    before { Puppet[:noop] = true }

    it 'shows the binary without a source, which does not exist yet' do
      is_expected.to contain_file("#{home}/.local/bin/helm").with(ensure: 'file', source: nil, checksum_value: nil)
    end
  end

  context 'with a member that leaves the extraction folder' do
    let(:facts) { on_supported_os['ubuntu-24.04-x86_64'].merge(user_home: home) }
    let(:params) { super().merge(assets: { 'linux-amd64' => asset('linux-amd64').merge('member' => '../helm') }) }

    it { is_expected.to compile.and_raise_error(%r{member}) }
  end

  context 'with a URL that is not https or file' do
    let(:facts) { on_supported_os['ubuntu-24.04-x86_64'].merge(user_home: home) }
    let(:params) { super().merge(assets: { 'linux-amd64' => asset('linux-amd64').merge('url' => 'http://example.com/helm') }) }

    it { is_expected.to compile.and_raise_error(%r{url}) }
  end

  context 'with another version that the module knows' do
    let(:facts) { on_supported_os['ubuntu-24.04-x86_64'].merge(user_home: home) }
    let(:params) { super().merge(version: '3.19.0') }

    it { is_expected.to contain_archive("#{home}/.cache/workstation/helm/3.19.0/helm-v3.19.0-linux-amd64.tar.gz").with_checksum('d' * 64) }
  end

  context 'with a version that the module does not know' do
    let(:facts) { on_supported_os['ubuntu-24.04-x86_64'].merge(user_home: home) }
    let(:params) { super().merge(version: '3.20.0') }

    it 'fails before any download, with the tool, the version, the asset and the known versions' do
      is_expected.to compile.and_raise_error(
        %r{workstation has no sha256 of helm 3\.20\.0 for linux-amd64 in workstation::checksums, and knows the versions 3\.19\.0, 3\.22\.1},
      )
    end
  end

  context 'with the sha256 of an archive and without the sha256 of its binary' do
    let(:facts) { on_supported_os['ubuntu-24.04-x86_64'].merge(user_home: home) }
    let(:params) { super().merge(binary_checksums: { '3.19.0' => { 'linux-amd64' => '2' * 64 } }) }

    it 'fails before any download, with the tool, the version, the platform and the known versions' do
      is_expected.to compile.and_raise_error(
        %r{workstation has no sha256 of the binary of helm 3\.22\.1 for linux-amd64 in workstation::binary_checksums, and knows the versions 3\.19\.0},
      )
    end
  end

  context 'with a version that the module knows without the asset of the platform' do
    let(:facts) { on_supported_os['windows-11-x86_64'].merge(user_home: 'C:/Users/runner') }
    let(:params) { super().merge(version: '3.19.0') }

    it { is_expected.to compile.and_raise_error(%r{no sha256 of helm 3\.19\.0 for windows-amd64}) }
  end

  context 'with a sha256 that is not one' do
    let(:facts) { on_supported_os['ubuntu-24.04-x86_64'].merge(user_home: home) }
    let(:params) { super().merge(checksums: { '3.22.1' => { 'linux-amd64' => 'abc' } }) }

    it { is_expected.to compile.and_raise_error(%r{checksums}) }
  end
end
