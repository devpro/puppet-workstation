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

  let(:title) { 'trivy' }
  let(:home) { '/home/runner' }
  let(:params) do
    {
      version: '0.76.2',
      url_template: 'https://example.com/v%{version}/trivy_%{version}.tar.gz',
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

    it 'downloads the archive and its bundle once for each version' do
      is_expected.to contain_archive(archive).with(source: 'https://example.com/v0.76.2/trivy_0.76.2.tar.gz', creates: extracted, cleanup: false)
      is_expected.to contain_archive(bundle).with(source: 'https://example.com/v0.76.2/trivy_0.76.2.tar.gz.sigstore.json', creates: extracted)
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
        creates: extracted,
      ).that_requires(['Class[workstation::cosign]', "Archive[#{archive}]", "Archive[#{bundle}]"])
    end

    it 'extracts only after the check' do
      is_expected.to contain_exec('extract trivy 0.76.2').with(
        command: ['/usr/bin/tar', '-xf', archive, '-C', "#{release}/extract", 'trivy'],
        creates: extracted,
      ).that_requires('Exec[verify trivy 0.76.2]')
    end

    it 'installs the binary only after the extraction' do
      is_expected.to contain_file("#{home}/.local/bin/trivy").with(
        ensure: 'file', source: extracted, checksum: 'sha256', mode: '0755',
      ).that_requires('Exec[extract trivy 0.76.2]')
    end
  end

  context 'on Windows' do
    let(:facts) { on_supported_os['windows-11-x86_64'].merge(user_home: home) }
    let(:home) { 'C:/Users/runner' }

    it { is_expected.to compile.with_all_deps }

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

    it { is_expected.to contain_file("#{home}/.local/bin/trivy.exe").with(source: "file:///#{extracted}", mode: nil) }
  end

  # gives each dry run a home of its own, because rspec-puppet caches a catalog by its facts and parameters, and not by the settings
  context 'in a dry run before the extraction' do
    let(:facts) { on_supported_os['ubuntu-24.04-x86_64'].merge(user_home: home) }
    let(:home) { '/home/dry-run' }

    before { Puppet[:noop] = true }

    it 'shows the binary without a source, which does not exist yet' do
      is_expected.to contain_file("#{home}/.local/bin/trivy").with(ensure: 'file', source: nil)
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
    let(:params) { super().merge(url_template: 'http://example.com/trivy.tar.gz') }

    it { is_expected.to compile.and_raise_error(%r{url_template}) }
  end

  context 'with an argument that Windows would split' do
    let(:facts) { on_supported_os['windows-11-x86_64'].merge(user_home: 'C:/Users/runner') }
    let(:params) { super().merge(identity_regexp: '^a" "b') }

    it { is_expected.to compile.and_raise_error(%r{cannot give the argument}) }
  end
end
