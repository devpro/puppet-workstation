# frozen_string_literal: true

require 'spec_helper'

describe 'workstation::executable' do
  context 'on Linux' do
    let(:facts) { { os: { 'family' => 'Debian' } } }

    it { is_expected.to run.with_params('trivy').and_return('trivy') }
  end

  context 'on Windows' do
    let(:facts) { { os: { 'family' => 'windows' } } }

    it { is_expected.to run.with_params('trivy').and_return('trivy.exe') }
  end
end
