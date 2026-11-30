# frozen_string_literal: true

require 'spec_helper'
require 'tmpdir'
require 'yaml'

describe 'workstation_sha256' do
  let(:home) { Dir.mktmpdir }
  let(:bin_dir) { File.join(home, '.local', 'bin') }
  let(:platform) { "#{Gem.win_platform? ? 'windows' : 'linux'}-amd64" }
  let(:binaries) { YAML.load_file(File.expand_path('../../../data/common.yaml', __dir__)).fetch('workstation::binary_checksums') }

  def write(tool, content)
    FileUtils.mkdir_p(bin_dir)
    File.write(File.join(bin_dir, Gem.win_platform? ? "#{tool}.exe" : tool), content)
  end

  before do
    Facter.clear
    allow(Dir).to receive(:home).and_return(home)
    allow(Facter).to receive(:value).and_call_original
    allow(Facter).to receive(:value).with(:os).and_return('hardware' => 'x86_64')
    load File.expand_path('../../../lib/facter/workstation_sha256.rb', __dir__)
  end

  after { FileUtils.remove_entry(home) }

  it 'gives no hash without the binary' do
    expect(Facter.fact(:workstation_sha256).value).to eq({})
  end

  it 'gives the version and the sha256 of the data for a binary that has it, so that the value comes from the module' do
    # gives a file with the sha256 of the data, as a stub of the digest, because the test has no binary of the release
    reviewed = binaries.dig('zizmor', '1.33.1', platform)
    write('zizmor', 'zizmor')
    allow(Digest::SHA256).to receive(:file).and_call_original
    allow(Digest::SHA256).to receive(:file).with(File.join(bin_dir, Gem.win_platform? ? 'zizmor.exe' : 'zizmor')).and_return(instance_double(Digest::SHA256, hexdigest: reviewed))
    expect(Facter.fact(:workstation_sha256).value).to eq('zizmor' => { 'version' => '1.33.1', 'sha256' => reviewed })
  end

  it 'marks each binary that IstarCI pins as untrusted when no version of the data has its sha256' do
    %w[gitleaks trivy zizmor poutine].each { |tool| write(tool, tool) }
    expect(Facter.fact(:workstation_sha256).value).to eq(
      %w[gitleaks trivy zizmor poutine].to_h { |tool| [tool, { 'untrusted' => Digest::SHA256.hexdigest(tool) }] },
    )
  end
end
