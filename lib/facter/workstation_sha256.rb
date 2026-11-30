# frozen_string_literal: true

require 'digest'
require 'yaml'

# gives the sha256 of each tool that IstarCI pins, for ~/.istarci/config.yml, from the data of the module, and never from a file of the machine:
# the version and the sha256 of the data when the binary of the folder of the tools has it, else the sha256 of the binary as untrusted
Facter.add(:workstation_sha256) do
  setcode do
    # reads the data next to the fact, so that the values come from the commit of the module that Puppet runs
    data_file = File.expand_path('../../data/common.yaml', __dir__)
    next nil unless File.file?(data_file)

    binaries = YAML.safe_load_file(data_file).fetch('workstation::binary_checksums', {})
    os = Gem.win_platform? ? 'windows' : 'linux'
    architecture = %r{\A(aarch64|arm64)\z}i.match?(Facter.value(:os)&.dig('hardware').to_s) ? 'arm64' : 'amd64'
    platform = "#{os}-#{architecture}"
    extension = Gem.win_platform? ? '.exe' : ''
    %w[gitleaks trivy zizmor poutine].each_with_object({}) do |tool, hashes|
      path = File.join(Dir.home, '.local', 'bin', "#{tool}#{extension}")
      next unless File.file?(path)

      local = Digest::SHA256.file(path).hexdigest
      version, = binaries.fetch(tool, {}).find { |_, platforms| platforms[platform] == local }
      hashes[tool] = version ? { 'version' => version, 'sha256' => local } : { 'untrusted' => local }
    end
  end
end
