# frozen_string_literal: true

require 'digest'
require 'fileutils'
require 'json'
require 'net/http'
require 'rbconfig'
require 'tmpdir'
require 'uri'
require 'yaml'

# installs the modules that this module needs, from the Forge, after a check of the sha256 that modules.lock.yaml gives
class WorkstationModules
  FORGE = 'https://forgeapi.puppet.com'
  MAX_REDIRECTS = 3

  attr_reader :root, :target

  def initialize(root, target: File.join(root, '.vendor', 'modules'))
    @root = root
    @target = target
  end

  # gives each module of modules.lock.yaml, with its version and its sha256
  def locked
    YAML.safe_load_file(File.join(root, 'modules.lock.yaml')).fetch('modules')
  end

  # installs every module again in a new folder, then replaces .vendor/modules with it,
  # so that a failure keeps the modules of the last install, and a module that the lock file no longer gives goes away
  def install
    staging = "#{target}.new"
    FileUtils.rm_rf(staging)
    FileUtils.mkdir_p(staging)
    Dir.mktmpdir('workstation-modules') do |dir|
      locked.each do |name, pin|
        file = File.join(dir, "#{name}-#{pin.fetch('version')}.tar.gz")
        download("#{FORGE}/v3/files/#{File.basename(file)}", file)
        verify(file, pin.fetch('sha256'))
        puppet_install(file, staging)
      end
    end
    refresh(staging)
    FileUtils.rm_rf(target)
    File.rename(staging, target)
  ensure
    FileUtils.rm_rf(staging)
  end

  # installs this module again from its package, so that a run uses the files that the Forge would publish
  def refresh(dir = target)
    missing = locked.keys.reject { |name| File.directory?(File.join(dir, name.split('-', 2).last)) }
    raise "#{dir} has no #{missing.join(', ')}, which task install installs" unless missing.empty?

    require 'puppet/modulebuilder'
    Dir.mktmpdir('workstation-package') do |package_dir|
      puppet_install(Puppet::Modulebuilder::Builder.new(root, package_dir).build, dir, '--force')
    end
  end

  # sets the next patch version in metadata.json, and changes only that line, so that the rest of the file stays as it is
  def bump
    file = File.join(root, 'metadata.json')
    text = File.read(file)
    version = JSON.parse(text).fetch('version')
    major, minor, patch = version.match(%r{\A(\d+)\.(\d+)\.(\d+)\z})&.captures&.map(&:to_i)
    raise "metadata.json has the version #{version}, which is not major.minor.patch" if major.nil?

    line = %("version": "#{version}")
    raise "metadata.json has #{line} more than one time" unless text.scan(line).one?

    bumped = "#{major}.#{minor}.#{patch + 1}"
    File.write(file, text.sub(line, %("version": "#{bumped}")))
    bumped
  end

  # builds the package of a release, and writes its sha256 in the form of sha256sum, so that sha256sum --check reads it
  def package(dir = File.join(root, 'pkg'))
    require 'puppet/modulebuilder'
    file = Puppet::Modulebuilder::Builder.new(root, dir).build
    File.write("#{file}.sha256", "#{Digest::SHA256.file(file).hexdigest}  #{File.basename(file)}\n")
    file
  end

  # raises when the file is not the one of the lock file, so that Puppet never reads it
  def verify(file, sha256)
    actual = Digest::SHA256.file(file).hexdigest
    return if actual == sha256

    raise "#{File.basename(file)} has the sha256 #{actual}, and modules.lock.yaml gives #{sha256}"
  end

  # downloads with https only, also after a redirect
  def download(url, file, redirects = MAX_REDIRECTS)
    uri = URI(url)
    raise "#{url} does not use https" unless uri.scheme == 'https'

    Net::HTTP.start(uri.host, uri.port, use_ssl: true) do |http|
      http.request(Net::HTTP::Get.new(uri)) do |response|
        case response
        when Net::HTTPRedirection
          raise "#{url} redirects more than #{MAX_REDIRECTS} times" if redirects.zero?

          return download(URI.join(url, response['location']).to_s, file, redirects - 1)
        when Net::HTTPSuccess
          File.open(file, 'wb') { |io| response.read_body { |chunk| io.write(chunk) } }
        else
          raise "#{url} gave the HTTP status #{response.code}"
        end
      end
    end
  end

  private

  # runs the puppet of the bundle with the ruby of the bundle, so that the command is the same on Linux and on Windows,
  # with only the folder in the modulepath, because OpenVox 9 skips a module that another folder of the modulepath of puppet.conf has
  def puppet_install(package, dir, *options)
    system(RbConfig.ruby, Gem.bin_path('openvox', 'puppet'), 'module', 'install', package,
           '--ignore-dependencies', '--modulepath', dir, '--target-dir', dir, *options, exception: true)
  end
end
