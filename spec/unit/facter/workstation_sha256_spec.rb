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

  it 'gives the sha256 of the binary in the folder of the tools' do
    binary = File.join(home, '.local', 'bin', Gem.win_platform? ? 'trivy.exe' : 'trivy')
    FileUtils.mkdir_p(File.dirname(binary))
    File.write(binary, 'trivy')
    expect(Facter.fact(:workstation_sha256).value).to eq('trivy' => Digest::SHA256.hexdigest('trivy'))
  end
end
