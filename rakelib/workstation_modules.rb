# frozen_string_literal: true

require 'digest'
require 'fileutils'
require 'json'
require 'rbconfig'
require 'tmpdir'
require 'yaml'
require_relative '../scripts/install'

# installs the modules that this module needs, from the Forge, after a check of the sha256 that modules.lock.yaml gives
class WorkstationModules
  FORGE = WorkstationInstall::FORGE
  # gives each line that names the release, so that the script and the docs of a tag install the package of the same tag
  VERSION_LINES = [
    ['metadata.json', ->(version) { %("version": "#{version}") }],
    ['scripts/install.rb', ->(version) { "VERSION = '#{version}'" }],
    ['scripts/install.sh', ->(version) { "\nversion=#{version}\n" }],
    *%w[README.md docs/usage.md].product(%w[sh rb]).map { |path, kind| [path, ->(version) { "/v#{version}/scripts/install.#{kind}" }] },
  ].freeze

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

  # sets the next patch version in each line of VERSION_LINES, and changes only these lines,
  # after a check of every file, so that a failure changes no file
  def bump
    version = JSON.parse(File.read(File.join(root, 'metadata.json'))).fetch('version')
    major, minor, patch = version.match(%r{\A(\d+)\.(\d+)\.(\d+)\z})&.captures&.map(&:to_i)
    raise "metadata.json has the version #{version}, which is not major.minor.patch" if major.nil?

    bumped = "#{major}.#{minor}.#{patch + 1}"
    texts = {}
    VERSION_LINES.each do |path, line|
      text = texts[path] || File.read(File.join(root, path))
      count = text.scan(line.call(version)).size
      raise "#{path} has #{line.call(version).strip} #{count} times, and not one time" unless count == 1

      texts[path] = text.sub(line.call(version), line.call(bumped))
    end
    texts.each { |path, text| File.write(File.join(root, path), text) }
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
    WorkstationInstall.verify(file, sha256, 'modules.lock.yaml')
  end

  # downloads with https only, as the install script does
  def download(url, file)
    WorkstationInstall.download(url, file)
  end

  private

  # runs the puppet of the bundle with the ruby of the bundle, so that the command is the same on Linux and on Windows,
  # with only the folder in the modulepath, because OpenVox 9 skips a module that another folder of the modulepath of puppet.conf has
  def puppet_install(package, dir, *options)
    system(RbConfig.ruby, Gem.bin_path('openvox', 'puppet'), 'module', 'install', package,
           '--ignore-dependencies', '--modulepath', dir, '--target-dir', dir, *options, exception: true)
  end
end
