# frozen_string_literal: true

require 'spec_helper'

describe 'workstation::signed_release' do
  def release
    "#{home}/.cache/workstation/trivy/0.76.2"
  end

  def archive
    "#{release}/trivy_0.76.2.tar.gz"
  end

  def bundle
    "#{archive}.sigstore.json"
  end

  # gives the binary of the operating system of the facts, as the module does, and not of the machine that runs the tests
  def extracted
    "#{release}/extract/#{(facts.dig(:os, 'family') == 'windows') ? 'trivy.exe' : 'trivy'}"
  end

  def asset(member)
    { 'url' => 'https://example.com/v{version}/trivy_{version}.tar.gz', 'member' => member }
  end

  let(:title) { 'trivy' }
  let(:home) { '/home/runner' }
  let(:params) do
    {
      version: '0.76.2',
      assets: { 'linux-amd64' => asset('trivy'), 'windows-amd64' => asset('trivy.exe') },
      checksums: { '0.76.2' => { 'linux-amd64' => 'a' * 64, 'windows-amd64' => 'c' * 64 } },
      binary_checksums: { '0.76.2' => { 'linux-amd64' => 'b' * 64, 'windows-amd64' => 'd' * 64 } },
      identity_regexp: '^https://example\.com/',
      oidc_issuer: 'https://token.actions.githubusercontent.com',
      bin_dir: "#{home}/.local/bin",
      cache_dir: "#{home}/.cache/workstation",
    }
  end

  context 'on Linux' do
    let(:facts) { on_supported_os['ubuntu-24.04-x86_64'].merge(user_home: home) }

    it { is_expected.to compile.with_all_deps }
    it { is_expected.to contain_class('workstation::cosign') }

    it 'downloads the archive and its bundle once for each version, and checks the sha256 of the archive on each run' do
      is_expected.to contain_archive(archive).with(
        source: 'https://example.com/v0.76.2/trivy_0.76.2.tar.gz', checksum: 'a' * 64, checksum_type: 'sha256', checksum_verify: true, creates: nil, cleanup: false,
      )
      is_expected.to contain_exec('remove bundle trivy 0.76.2').with(
        command: ['/usr/bin/rm', '-f', bundle],
        onlyif: [['/usr/bin/test', '-e', bundle]],
        unless: [check],
      )
      is_expected.to contain_archive(bundle).with(source: 'https://example.com/v0.76.2/trivy_0.76.2.tar.gz.sigstore.json', creates: nil)
                                            .that_requires('Exec[remove bundle trivy 0.76.2]')
    end

    it 'retries each download with curl, and with no other provider' do
      retry_options = ['--retry', '3', '--retry-all-errors']
      is_expected.to contain_archive(archive).with(download_options: retry_options, provider: 'curl')
      is_expected.to contain_archive(bundle).with(download_options: retry_options, provider: 'curl')
    end

    it 'checks the signature with cosign, without a shell' do
      is_expected.to contain_exec('verify trivy 0.76.2').with(
        command: [
          "#{home}/.local/bin/cosign", 'verify-blob',
          '--bundle', bundle,
          '--certificate-identity-regexp', '^https://example\.com/',
          '--certificate-oidc-issuer', 'https://token.actions.githubusercontent.com',
          archive,
        ],
        unless: [check],
        creates: nil,
      ).that_requires(['Class[workstation::cosign]', "Archive[#{archive}]", "Archive[#{bundle}]"])
    end

    it 'keeps the TUF metadata of Sigstore in the cache of the user, and not in /tmp' do
      is_expected.to contain_exec('verify trivy 0.76.2').with_environment(["TUF_ROOT=#{home}/.cache/workstation/sigstore"])
    end

    it 'extracts only after the check, when the extracted binary does not have the sha256 of the data' do
      is_expected.to contain_exec('extract trivy 0.76.2').with(
        command: ['/usr/bin/tar', '-xf', archive, '-C', "#{release}/extract", 'trivy'],
        unless: [check],
      ).that_requires('Exec[verify trivy 0.76.2]')
    end

    it 'installs the binary only after the extraction, and only with the sha256 of the data' do
      is_expected.to contain_file("#{home}/.local/bin/trivy").with(
        ensure: 'file', source: extracted, checksum: 'sha256', checksum_value: 'b' * 64, mode: '0755',
      ).that_requires('Exec[extract trivy 0.76.2]')
    end

    def check
      ['/bin/sh', '-c', 'test "$(/usr/bin/sha256sum < "$1")" = "$2  -"', 'sh', extracted, 'b' * 64]
    end
  end

  context 'on Windows' do
    let(:facts) { on_supported_os['windows-11-x86_64'].merge(user_home: home) }
    let(:home) { 'C:/Users/runner' }

    it { is_expected.to compile.with_all_deps }

    it 'keeps the default provider of archive, which downloads with Ruby' do
      is_expected.to contain_archive(archive).with_provider(nil)
      is_expected.to contain_archive(bundle).with_provider(nil)
    end

    it 'quotes each argument, because Windows takes the command as a string' do
      is_expected.to contain_exec('verify trivy 0.76.2').with_command(
        "\"#{home}/.local/bin/cosign.exe\" \"verify-blob\" \"--bundle\" \"#{bundle}\" " \
        '"--certificate-identity-regexp" "^https://example\.com/" ' \
        "\"--certificate-oidc-issuer\" \"https://token.actions.githubusercontent.com\" \"#{archive}\"",
      )
    end

    it 'extracts the exe with the tar of Windows' do
      is_expected.to contain_exec('extract trivy 0.76.2').with_command(
        "\"C:\\WINDOWS\\system32\\tar.exe\" \"-xf\" \"#{archive}\" \"-C\" \"#{release}/extract\" \"trivy.exe\"",
      )
    end

    it 'checks the extracted binary with PowerShell' do
      is_expected.to contain_exec('extract trivy 0.76.2').with_unless(
        [
          '"C:\\WINDOWS\\system32\\WindowsPowerShell\\v1.0\\powershell.exe" "-NoProfile" "-NonInteractive" "-Command" ' \
          "\"exit [int]((Get-FileHash -Algorithm SHA256 -LiteralPath '#{extracted}').Hash -ne '#{'d' * 64}')\"",
        ],
      )
    end

    it 'removes a cached bundle with PowerShell before a check' do
      is_expected.to contain_exec('remove bundle trivy 0.76.2').with(
        command: '"C:\\WINDOWS\\system32\\WindowsPowerShell\\v1.0\\powershell.exe" "-NoProfile" "-NonInteractive" "-Command" ' \
                 "\"Remove-Item -Force -LiteralPath '#{bundle}'\"",
        onlyif: [
          '"C:\\WINDOWS\\system32\\WindowsPowerShell\\v1.0\\powershell.exe" "-NoProfile" "-NonInteractive" "-Command" ' \
          "\"exit [int](-not (Test-Path -LiteralPath '#{bundle}'))\"",
        ],
      )
    end

    it { is_expected.to contain_file("#{home}/.local/bin/trivy.exe").with(source: "file:///#{extracted}", checksum_value: 'd' * 64, mode: nil) }
  end

  # gives each dry run a home of its own, because rspec-puppet caches a catalog by its facts and parameters, and not by the settings
  context 'in a dry run before the extraction' do
    let(:facts) { on_supported_os['ubuntu-24.04-x86_64'].merge(user_home: home) }
    let(:home) { '/home/dry-run' }

    before { Puppet[:noop] = true }

    it 'shows the binary without a source, which does not exist yet' do
      is_expected.to contain_file("#{home}/.local/bin/trivy").with(ensure: 'file', source: nil, checksum_value: nil)
    end
  end

  # uses the facts of the machine that runs the tests, because the check reads its disk,
  # and rspec-puppet reads a path as one of the operating system of the facts
  context 'in a dry run after the extraction' do
    let(:windows) { Gem.win_platform? }
    let(:facts) { on_supported_os[windows ? 'windows-11-x86_64' : 'ubuntu-24.04-x86_64'].merge(user_home: home) }
    let(:home) { Dir.mktmpdir('home') }

    before do
      Puppet[:noop] = true
      FileUtils.mkdir_p(File.dirname(extracted))
      FileUtils.touch(extracted)
    end

    after { FileUtils.rm_rf(home) }

    it { is_expected.to contain_file("#{home}/.local/bin/#{File.basename(extracted)}").with(source: windows ? "file:///#{extracted}" : extracted) }
  end

  context 'with a version that leaves the cache' do
    let(:facts) { on_supported_os['ubuntu-24.04-x86_64'].merge(user_home: home) }
    let(:params) { super().merge(version: '../0.76.2') }

    it { is_expected.to compile.and_raise_error(%r{version}) }
  end

  context 'with a URL that is not https or file' do
    let(:facts) { on_supported_os['ubuntu-24.04-x86_64'].merge(user_home: home) }
    let(:params) { super().merge(assets: { 'linux-amd64' => asset('trivy').merge('url' => 'http://example.com/trivy.tar.gz') }) }

    it { is_expected.to compile.and_raise_error(%r{url}) }
  end

  context 'without an archive for the platform' do
    let(:facts) { on_supported_os['ubuntu-24.04-x86_64'].merge(user_home: home) }
    let(:params) { super().merge(assets: { 'windows-amd64' => asset('trivy.exe') }) }

    it { is_expected.to compile.and_raise_error(%r{workstation has no archive of trivy for linux-amd64}) }
  end

  context 'with a version that the module does not know' do
    let(:facts) { on_supported_os['ubuntu-24.04-x86_64'].merge(user_home: home) }
    let(:params) { super().merge(version: '0.0.0') }

    it 'fails before any download, with the tool, the version, the platform and the known versions' do
      is_expected.to compile.and_raise_error(
        %r{workstation has no sha256 of trivy 0\.0\.0 for linux-amd64 in workstation::checksums and workstation::binary_checksums, and knows the versions 0\.76\.2},
      )
    end
  end

  context 'with the sha256 of the archive and without the sha256 of the binary' do
    let(:facts) { on_supported_os['ubuntu-24.04-x86_64'].merge(user_home: home) }
    let(:params) { super().merge(binary_checksums: {}) }

    it { is_expected.to compile.and_raise_error(%r{no sha256 of trivy 0\.76\.2 for linux-amd64}) }
  end

  context 'with an argument that Windows would split' do
    let(:facts) { on_supported_os['windows-11-x86_64'].merge(user_home: 'C:/Users/runner') }
    let(:params) { super().merge(identity_regexp: '^a" "b') }

    it { is_expected.to compile.and_raise_error(%r{cannot give the argument}) }
  end

  context 'with a bundle path that has a single quote on Windows' do
    let(:facts) { on_supported_os['windows-11-x86_64'].merge(user_home: 'C:/Users/runner') }
    let(:params) { super().merge(bundle_suffix: ".sig'store.json") }

    it { is_expected.to compile.and_raise_error(%r{cannot remove}) }
  end
end
