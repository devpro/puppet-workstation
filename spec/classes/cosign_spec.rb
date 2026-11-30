# frozen_string_literal: true

require 'spec_helper'

describe 'workstation::cosign' do
  let(:base_url) { 'https://github.com/sigstore/cosign/releases/download/v3.1.6' }

  context 'on Linux amd64' do
    let(:facts) { on_supported_os['ubuntu-24.04-x86_64'].merge(user_home: '/home/runner') }

    it { is_expected.to compile.with_all_deps }

    it 'downloads the binary only with the sha256 of the data' do
      is_expected.to contain_file('/home/runner/.local/bin/cosign').with(
        ensure: 'file',
        source: "#{base_url}/cosign-linux-amd64",
        checksum: 'sha256',
        checksum_value: '318a99ade4156a0c4113aa983b46c0a0830fa7896a096c63121ee47b610a94c6',
        mode: '0755',
      )
    end
  end

  context 'on Linux arm64' do
    let(:facts) do
      os_facts = on_supported_os['ubuntu-24.04-x86_64']
      os_facts.merge(user_home: '/home/runner', os: os_facts[:os].merge('hardware' => 'aarch64'))
    end

    it { is_expected.to contain_file('/home/runner/.local/bin/cosign').with_source("#{base_url}/cosign-linux-arm64") }
  end

  context 'on Windows' do
    let(:facts) { on_supported_os['windows-11-x86_64'].merge(user_home: 'C:/Users/runner') }

    it 'installs the exe, and leaves the permissions to Windows' do
      is_expected.to contain_file('C:/Users/runner/.local/bin/cosign.exe').with(
        source: "#{base_url}/cosign-windows-amd64.exe",
        checksum_value: '0a5abb35f16b18266d6f3991cb69f8933c4449c1eafb475ae57bde554b273ddf',
        mode: nil,
      )
    end
  end

  context 'without the sha256 of the binary of the node' do
    let(:facts) { on_supported_os['ubuntu-24.04-x86_64'].merge(user_home: '/home/runner') }
    let(:params) { { sha256: { 'cosign-linux-arm64' => 'a' * 64 } } }

    it { is_expected.to compile.and_raise_error(%r{has no sha256 for cosign-linux-amd64}) }
  end

  context 'with a sha256 that is not one' do
    let(:facts) { on_supported_os['ubuntu-24.04-x86_64'].merge(user_home: '/home/runner') }
    let(:params) { { sha256: { 'cosign-linux-amd64' => 'abc' } } }

    it { is_expected.to compile.and_raise_error(%r{sha256}) }
  end
end
