# frozen_string_literal: true

require 'digest'
require 'fileutils'
require 'open3'
require 'tmpdir'

# runs scripts/install.sh with bash, with a curl that gives one archive and a puppet that records its arguments
describe 'scripts/install.sh', if: !Gem.win_platform? do
  let(:dir) { Dir.mktmpdir('workstation-install-sh') }
  let(:clone) { File.join(dir, 'clone') }

  # writes a clone with one module in its lock file and the package of task build, and the fake commands
  before do
    FileUtils.mkdir_p([File.join(clone, 'pkg'), File.join(dir, 'bin')])
    File.write(File.join(clone, 'metadata.json'), %({\n  "name": "devpro-workstation",\n  "version": "1.2.3"\n}\n))
    File.write(File.join(clone, 'modules.lock.yaml'), "---\nmodules:\n  puppet-archive:\n    version: 9.0.0\n    sha256: #{Digest::SHA256.hexdigest('archive')}\n")
    File.write(File.join(clone, 'pkg', 'devpro-workstation-1.2.3.tar.gz'), 'package')
    File.write(File.join(clone, 'pkg', 'devpro-workstation-1.2.3.tar.gz.sha256'), "#{Digest::SHA256.hexdigest('package')}  devpro-workstation-1.2.3.tar.gz\n")
    File.write(File.join(dir, 'bin', 'curl'), %(#!/bin/sh\nwhile [ "$1" != "-o" ]; do shift; done\nprintf archive > "$2"\necho "$3" >> "#{dir}/curl.log"\n))
    File.write(File.join(dir, 'bin', 'puppet'), %(#!/bin/sh\necho "$@" >> "#{dir}/puppet.log"\n))
    FileUtils.chmod(0o755, Dir[File.join(dir, 'bin', '*')])
  end

  after { FileUtils.rm_rf(dir) }

  def install
    script = File.expand_path('../../scripts/install.sh', __dir__)
    env = { 'PATH' => "#{File.join(dir, 'bin')}:/usr/bin:/bin", 'WORKSTATION_SOURCE' => clone }
    Open3.capture2e(env, 'bash', script)
  end

  def logged(name)
    path = File.join(dir, "#{name}.log")
    File.exist?(path) ? File.read(path).lines.map(&:chomp) : []
  end

  it 'downloads the modules of the lock file from the Forge, then installs them and the package, each with --force' do
    output, status = install
    expect(status).to be_success, output
    expect(logged('curl')).to eq(['https://forgeapi.puppet.com/v3/files/puppet-archive-9.0.0.tar.gz'])
    expect(logged('puppet')).to match([%r{/puppet-archive-9\.0\.0\.tar\.gz --ignore-dependencies --force\z}, %r{/devpro-workstation-1\.2\.3\.tar\.gz --ignore-dependencies --force\z}])
    expect(output).to include("devpro-workstation-1.2.3.tar.gz comes from #{clone}, and has no signature").and include('devpro-workstation 1.2.3 is installed')
  end

  it 'refuses a module of the Forge that is not the one of the lock file, before Puppet reads it' do
    File.write(File.join(clone, 'modules.lock.yaml'), "---\nmodules:\n  puppet-archive:\n    version: 9.0.0\n    sha256: #{'0' * 64}\n")
    output, status = install
    expect(status).not_to be_success
    expect(output).to match(%r{puppet-archive-9.0.0.tar.gz has the sha256 [0-9a-f]{64}, and modules.lock.yaml gives 0{64}})
    expect(logged('puppet')).to be_empty
  end

  it 'refuses a package that is not the one of its sha256, before Puppet reads any module' do
    File.write(File.join(clone, 'pkg', 'devpro-workstation-1.2.3.tar.gz'), 'another package')
    output, status = install
    expect(status).not_to be_success
    expect(output).to match(%r{devpro-workstation-1.2.3.tar.gz has the sha256 [0-9a-f]{64}, and devpro-workstation-1.2.3.tar.gz.sha256 gives})
    expect(logged('puppet')).to be_empty
  end
end
