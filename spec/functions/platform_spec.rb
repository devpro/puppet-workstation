# frozen_string_literal: true

require 'spec_helper'

describe 'workstation::platform' do
  {
    %w[Debian x86_64] => 'linux-amd64',
    %w[Debian aarch64] => 'linux-arm64',
    %w[windows x86_64] => 'windows-amd64',
    %w[windows ARM64] => 'windows-arm64',
  }.each do |(family, hardware), platform|
    context "with the family #{family} and the hardware #{hardware}" do
      let(:facts) { { os: { 'family' => family, 'hardware' => hardware } } }

      it { is_expected.to run.and_return(platform) }
    end
  end
end
