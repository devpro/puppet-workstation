# frozen_string_literal: true

require 'spec_helper'
require 'tmpdir'

describe 'workstation_sha256' do
  let(:home) { Dir.mktmpdir }

  before do
    Facter.clear
    allow(Dir).to receive(:home).and_return(home)
    load File.expand_path('../../../lib/facter/workstation_sha256.rb', __dir__)
  end

  after { FileUtils.remove_entry(home) }

  it 'gives no hash without the binary' do
    expect(Facter.fact(:workstation_sha256).value).to eq({})
  end

  it 'gives the sha256 of each binary that IstarCI pins, in the folder of the tools' do
    bin_dir = File.join(home, '.local', 'bin')
    FileUtils.mkdir_p(bin_dir)
    %w[gitleaks trivy].each { |tool| File.write(File.join(bin_dir, Gem.win_platform? ? "#{tool}.exe" : tool), tool) }
    expect(Facter.fact(:workstation_sha256).value).to eq(
      'gitleaks' => Digest::SHA256.hexdigest('gitleaks'),
      'trivy' => Digest::SHA256.hexdigest('trivy'),
    )
  end
end
