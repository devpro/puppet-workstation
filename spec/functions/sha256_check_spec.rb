# frozen_string_literal: true

require 'spec_helper'

describe 'workstation::sha256_check' do
  let(:sha256) { 'a' * 64 }

  context 'on Linux' do
    let(:facts) { { os: { 'family' => 'Debian' } } }

    it 'gives the path and the sha256 as arguments, so that no value becomes code' do
      is_expected.to run.with_params('/tmp/a b; c', sha256)
                        .and_return(['/bin/sh', '-c', 'test "$(/usr/bin/sha256sum < "$1")" = "$2  -"', 'sh', '/tmp/a b; c', sha256])
    end

    it { is_expected.to run.with_params('/tmp/a', 'abc').and_raise_error(%r{sha256}) }
  end

  context 'on Windows' do
    let(:facts) { { os: { 'family' => 'windows', 'windows' => { 'system32' => 'C:\\WINDOWS\\system32' } } } }

    it 'gives a command of PowerShell' do
      is_expected.to run.with_params('C:/a b/c.exe', sha256).and_return(
        '"C:\\WINDOWS\\system32\\WindowsPowerShell\\v1.0\\powershell.exe" "-NoProfile" "-NonInteractive" "-Command" ' \
        "\"exit [int]((Get-FileHash -Algorithm SHA256 -LiteralPath 'C:/a b/c.exe').Hash -ne '#{sha256}')\"",
      )
    end

    it { is_expected.to run.with_params("C:/a'b/c.exe", sha256).and_raise_error(%r{cannot check the sha256 of C:/a'b/c.exe on Windows}) }
  end
end
