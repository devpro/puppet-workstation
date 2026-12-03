# frozen_string_literal: true

# Installs or updates, as the user, the module devpro-workstation of one release and the modules of the Forge that it needs.
# Each archive goes to Puppet only after a check of its sha256: modules.lock.yaml of the same tag for the modules of the Forge,
# and the sha256 of the release for the package, with a check of its signature when cosign is on the PATH.
# The script needs only the Ruby of OpenVox, so that it runs in the Command Prompt of Windows, and scripts/install.sh does the same on Linux.
#
# Usage, with the version of the release in the address:
#   curl -fsSL https://raw.githubusercontent.com/devpro/puppet-workstation/v<version>/scripts/install.rb | ruby
# WORKSTATION_SOURCE=<clone> takes the lock file and the package of task build from a clone, to test a release before it exists.

require 'digest'
require 'fileutils'
require 'json'
require 'net/http'
require 'rbconfig'
require 'tmpdir'
require 'uri'
require 'yaml'

# installs a release of the module and its dependencies with puppet module install
class WorkstationInstall
  # gives the release of this commit, which rake modules:bump keeps the same as metadata.json
  VERSION = '0.1.2'
  REPOSITORY = 'devpro/puppet-workstation'
  FORGE = 'https://forgeapi.puppet.com'
  MAX_REDIRECTS = 3
  # gives the identity of the workflow that signs each release, the same as in docs/usage.md
  SIGNER = [
    '--type', 'slsaprovenance1',
    '--certificate-identity-regexp', '^https://github\.com/devpro/github-workflow-parts/\.github/workflows/reusable-puppet-publication\.yml@',
    '--certificate-oidc-issuer', 'https://token.actions.githubusercontent.com',
    '--certificate-github-workflow-repository', REPOSITORY,
    '--certificate-github-workflow-ref', 'refs/heads/main',
  ].freeze

  # runs the commands of the install, apart from the class, so that a test records them
  class Shell
    def run(*command)
      system(*command, exception: true)
    end

    def found?(command)
      system(command, 'version', out: File::NULL, err: File::NULL) ? true : false
    end
  end

  attr_reader :source

  def initialize(source: ENV.fetch('WORKSTATION_SOURCE', nil), out: $stdout, shell: Shell.new)
    @source = (File.expand_path(source) unless source.nil? || source.empty?)
    @out = out
    @shell = shell
  end

  # gives the version of metadata.json for a clone, else the version of this script
  def version
    source ? JSON.parse(File.read(File.join(source, 'metadata.json'))).fetch('version') : VERSION
  end

  def package_name
    "devpro-workstation-#{version}.tar.gz"
  end

  # replaces each module with --force, so that the same command installs and updates
  def run
    Dir.mktmpdir('workstation-install') do |dir|
      locked(dir).each do |name, pin|
        file = File.join(dir, "#{name}-#{pin.fetch('version')}.tar.gz")
        self.class.download("#{FORGE}/v3/files/#{File.basename(file)}", file)
        self.class.verify(file, pin.fetch('sha256'), 'modules.lock.yaml')
        puppet('module', 'install', file, '--ignore-dependencies', '--force')
      end
      package = fetch_package(dir)
      puppet('module', 'install', package, '--ignore-dependencies', '--force')
    end
    @out.puts "devpro-workstation #{version} is installed"
  end

  # gives each module of modules.lock.yaml of the same commit as the package
  def locked(dir)
    file = source ? File.join(source, 'modules.lock.yaml') : File.join(dir, 'modules.lock.yaml')
    self.class.download("https://raw.githubusercontent.com/#{REPOSITORY}/v#{version}/modules.lock.yaml", file) unless source
    YAML.safe_load_file(file).fetch('modules')
  end

  # gives the package after the check of its sha256, and of its signature when cosign is there
  def fetch_package(dir)
    file = File.join(dir, package_name)
    if source
      FileUtils.cp(File.join(source, 'pkg', package_name), file)
      FileUtils.cp(File.join(source, 'pkg', "#{package_name}.sha256"), "#{file}.sha256")
    else
      ['', '.sha256', '.sigstore.json'].each do |suffix|
        self.class.download("https://github.com/#{REPOSITORY}/releases/download/v#{version}/#{package_name}#{suffix}", "#{file}#{suffix}")
      end
    end
    self.class.verify(file, File.read("#{file}.sha256").split.first, "#{package_name}.sha256")
    signature(file)
    file
  end

  # checks the signature with cosign, which the first run of Puppet installs, so that each update after it is checked
  def signature(file)
    if source
      @out.puts "#{package_name} comes from #{source}, and has no signature"
    elsif @shell.found?('cosign')
      @shell.run('cosign', 'verify-blob-attestation', '--bundle', "#{file}.sigstore.json", *SIGNER, file)
    else
      @out.puts "cosign is not on the PATH, so only the sha256 of #{package_name} is checked"
    end
  end

  # runs the puppet of the openvox gem with this ruby, as puppet.bat on Windows does, else the puppet of the PATH, such as a package of the system
  def puppet(*args)
    @shell.run(*puppet_command, *args)
  end

  def puppet_command
    [RbConfig.ruby, Gem.bin_path('openvox', 'puppet')]
  rescue Gem::GemNotFoundException
    ['puppet']
  end

  # raises when the file is not the one of the sha256, so that Puppet never reads it
  def self.verify(file, sha256, origin)
    actual = Digest::SHA256.file(file).hexdigest
    return if actual == sha256

    raise "#{File.basename(file)} has the sha256 #{actual}, and #{origin} gives #{sha256}"
  end

  # downloads with https only, also after a redirect
  def self.download(url, file, redirects = MAX_REDIRECTS)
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
end

# runs only as a script, so that the tasks of the clone load the class without an install
if $PROGRAM_NAME == __FILE__
  begin
    WorkstationInstall.new.run
  rescue StandardError => e
    warn "install: #{e.message}"
    exit 1
  end
end
