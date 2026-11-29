# frozen_string_literal: true

require 'digest'

# gives the sha256 of each tool that IstarCI pins, so that the user can update ~/.istarci/config.yml after a run
Facter.add(:workstation_sha256) do
  setcode do
    extension = Gem.win_platform? ? '.exe' : ''
    %w[gitleaks trivy].each_with_object({}) do |tool, hashes|
      path = File.join(Dir.home, '.local', 'bin', "#{tool}#{extension}")
      hashes[tool] = Digest::SHA256.file(path).hexdigest if File.file?(path)
    end
  end
end
