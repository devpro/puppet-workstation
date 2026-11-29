# frozen_string_literal: true

require 'spec_helper'

describe 'workstation::architecture' do
  {
    'x86_64' => 'amd64',
    'AMD64' => 'amd64',
    'aarch64' => 'arm64',
    'ARM64' => 'arm64',
  }.each do |hardware, architecture|
    context "with the hardware #{hardware}" do
      let(:facts) { { os: { 'hardware' => hardware } } }

      it { is_expected.to run.and_return(architecture) }
    end
  end

  context 'with another hardware' do
    let(:facts) { { os: { 'hardware' => 'riscv64' } } }

    it { is_expected.to run.and_raise_error(%r{no architecture riscv64}) }
  end
end
