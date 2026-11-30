# frozen_string_literal: true

require 'spec_helper'

describe 'workstation::command' do
  context 'on Linux' do
    let(:facts) { { os: { 'family' => 'Debian' } } }

    it { is_expected.to run.with_params(['/bin/echo', 'a; b']).and_return(['/bin/echo', 'a; b']) }
  end

  context 'on Windows' do
    let(:facts) { { os: { 'family' => 'windows' } } }

    it { is_expected.to run.with_params(['C:/bin/a.exe', 'b c']).and_return('"C:/bin/a.exe" "b c"') }
    it { is_expected.to run.with_params(['C:/bin/a.exe', 'b"c']).and_raise_error(%r{cannot give the argument b"c}) }
    it { is_expected.to run.with_params(['C:/bin/a.exe', 'C:\\b\\']).and_raise_error(%r{cannot give the argument}) }
  end
end
