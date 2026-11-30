# frozen_string_literal: true

require 'digest'
require 'fileutils'
require 'tmpdir'
require 'yaml'
require_relative 'workstation_modules'

# gives the sha256 of the binary in each archive of the data, from the archive that has the sha256 of workstation::checksums,
# so that the sha256 of a binary comes from the official release, and never from a file of the machine
class WorkstationBinaries
  CHECKSUMS = 'workstation::checksums'
  BINARIES = 'workstation::binary_checksums'

  attr_reader :root

  def initialize(root)
    @root = root
  end

  def data
    @data ||= YAML.safe_load_file(File.join(root, 'data', 'common.yaml'))
  end

  # gives the asset of each platform of each release, by name, from the releases of the profiles and the assets of trivy
  def assets
    releases = data.select { |key, _| key.end_with?('::releases') }.values.reduce({}, :merge)
    releases.merge('trivy' => data.fetch('workstation::profile::security::trivy_assets'))
  end

  # gives each archive whose binary has no sha256 in the data, as [name, version, platform, url, member, archive sha256]
  def missing
    known = data.fetch(BINARIES, {})
    assets.flat_map do |name, platforms|
      data.fetch(CHECKSUMS).fetch(name, {}).flat_map do |version, sha256|
        sha256.filter_map do |platform, archive_sha256|
          asset = platforms[platform]
          next if asset.nil? || !asset.key?('member') || known.dig(name, version, platform)

          [name, version, platform, asset['url'].gsub('{version}', version), asset['member'], archive_sha256]
        end
      end
    end
  end

  # gives the sha256 of the binary of each missing archive, by name, version and platform, as workstation::binary_checksums has them
  def compute
    modules = WorkstationModules.new(root)
    missing.each_with_object({}) do |(name, version, platform, url, member, archive_sha256), found|
      warn "#{name} #{version} #{platform}"
      Dir.mktmpdir('workstation-binary') do |dir|
        archive = File.join(dir, 'download', File.basename(url))
        extract_dir = File.join(dir, 'extract')
        FileUtils.mkdir_p([File.dirname(archive), extract_dir])
        modules.download(url, archive)
        verify(archive, archive_sha256)
        extract(archive, member, extract_dir)
        ((found[name] ||= {})[version] ||= {})[platform] = Digest::SHA256.file(File.join(extract_dir, member)).hexdigest
      end
    end
  end

  # raises when the archive is not the one of the data, so that nothing reads it
  def verify(file, sha256)
    actual = Digest::SHA256.file(file).hexdigest
    return if actual == sha256

    raise "#{File.basename(file)} has the sha256 #{actual}, and #{CHECKSUMS} gives #{sha256}"
  end

  private

  # uses the tar of Windows, because GNU tar on PATH reads a drive letter as a host, and unzip on Linux, because GNU tar reads no zip file
  def extract(archive, member, dir)
    command = if Gem.win_platform?
                [File.join(ENV.fetch('SystemRoot', 'C:/Windows'), 'System32', 'tar.exe'), '-xf', archive, '-C', dir, member]
              elsif archive.end_with?('.zip')
                ['unzip', '-o', '-q', archive, member, '-d', dir]
              else
                ['tar', '-xf', archive, '-C', dir, member]
              end
    system(*command, exception: true)
  end
end
