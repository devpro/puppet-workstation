# frozen_string_literal: true

require 'json'
require_relative '../../scripts/install'

# checks that the scripts and the docs give the release of metadata.json, which rake modules:bump changes in each of them
describe 'the install lines' do
  let(:root) { File.expand_path('../..', __dir__) }
  let(:version) { JSON.parse(File.read(File.join(root, 'metadata.json'))).fetch('version') }

  it 'are the release of metadata.json in the two scripts, so that the script of a tag installs the package of the same tag' do
    expect([WorkstationInstall::VERSION, File.read(File.join(root, 'scripts', 'install.sh'))[%r{^version=(.*)$}, 1]]).to eq([version, version])
  end

  ['README.md', 'docs/usage.md'].each do |path|
    it "are in #{path} one time each, bash for Linux and ruby for the Command Prompt, with the release of metadata.json" do
      text = File.read(File.join(root, path))
      address = "https://raw.githubusercontent.com/devpro/puppet-workstation/v#{version}/scripts"
      expect(text.scan("curl -fsSL #{address}/install.sh | bash").size).to eq(1)
      expect(text.scan("curl -fsSL #{address}/install.rb | ruby").size).to eq(1)
      expect(text.scan(%r{/v([^/]+)/scripts/install\.(?:sh|rb)}).flatten.uniq - ['<version>']).to eq([version])
    end
  end
end
