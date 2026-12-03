# frozen_string_literal: true

require 'json'
require 'stringio'
require_relative '../../scripts/install'

describe WorkstationInstall do
  subject(:install) { described_class.new(source: source, out: out, shell: shell) }

  let(:out) { StringIO.new }
  let(:source) { nil }
  let(:shell) { instance_double(WorkstationInstall::Shell, run: true, found?: false) }

  it 'installs the release of metadata.json, so that the script of a tag installs the package of the same tag' do
    metadata = File.expand_path('../../metadata.json', __dir__)
    expect(described_class::VERSION).to eq(JSON.parse(File.read(metadata)).fetch('version'))
  end

  context 'with a clone' do
    let(:source) { Dir.mktmpdir('workstation-clone') }

    # writes a clone with one module in its lock file and the package of task build
    before do
      File.write(File.join(source, 'metadata.json'), %({ "version": "1.2.3" }))
      File.write(File.join(source, 'modules.lock.yaml'), "modules:\n  puppet-archive:\n    version: 9.0.0\n    sha256: #{Digest::SHA256.hexdigest('archive')}\n")
      FileUtils.mkdir_p(File.join(source, 'pkg'))
      File.write(File.join(source, 'pkg', 'devpro-workstation-1.2.3.tar.gz'), 'package')
      File.write(File.join(source, 'pkg', 'devpro-workstation-1.2.3.tar.gz.sha256'), "#{Digest::SHA256.hexdigest('package')}  devpro-workstation-1.2.3.tar.gz\n")
      allow(described_class).to receive(:download) { |_url, file| File.write(file, 'archive') }
    end

    after { FileUtils.rm_rf(source) }

    it 'installs the modules of the lock file, then the package, each with --force, so that the same line updates' do
      install.run
      expect(shell).to have_received(:run).with(any_args, 'module', 'install', %r{/puppet-archive-9\.0\.0\.tar\.gz\z}, '--ignore-dependencies', '--force').ordered
      expect(shell).to have_received(:run).with(any_args, 'module', 'install', %r{/devpro-workstation-1\.2\.3\.tar\.gz\z}, '--ignore-dependencies', '--force').ordered
      expect(out.string).to include('devpro-workstation 1.2.3 is installed')
    end

    it 'downloads the modules of the Forge only' do
      install.run
      expect(described_class).to have_received(:download).with('https://forgeapi.puppet.com/v3/files/puppet-archive-9.0.0.tar.gz', anything).once
    end

    it 'refuses a module of the Forge that is not the one of the lock file, before Puppet reads it' do
      allow(described_class).to receive(:download) { |_url, file| File.write(file, 'another archive') }
      expect { install.run }.to raise_error(RuntimeError, %r{puppet-archive-9.0.0.tar.gz has the sha256 [0-9a-f]{64}, and modules.lock.yaml gives})
      expect(shell).not_to have_received(:run)
    end

    it 'refuses a package that is not the one of its sha256, before Puppet reads it' do
      File.write(File.join(source, 'pkg', 'devpro-workstation-1.2.3.tar.gz'), 'another package')
      expect { install.run }.to raise_error(RuntimeError, %r{devpro-workstation-1.2.3.tar.gz has the sha256 [0-9a-f]{64}, and devpro-workstation-1.2.3.tar.gz.sha256 gives})
      expect(shell).to have_received(:run).once
    end

    it 'says that the package of a clone has no signature' do
      install.run
      expect(out.string).to include("devpro-workstation-1.2.3.tar.gz comes from #{source}, and has no signature")
    end
  end

  context 'with a release' do
    let(:dir) { Dir.mktmpdir('workstation-release') }

    def release(suffix = '')
      "https://github.com/devpro/puppet-workstation/releases/download/v#{described_class::VERSION}/devpro-workstation-#{described_class::VERSION}.tar.gz#{suffix}"
    end

    # gives a package that its sha256 accepts
    before do
      allow(described_class).to receive(:download) do |url, file|
        File.write(file, url.end_with?('.sha256') ? "#{Digest::SHA256.hexdigest('package')}  #{File.basename(release)}\n" : 'package')
      end
    end

    after { FileUtils.rm_rf(dir) }

    it 'reads the lock file of the tag of the release' do
      allow(described_class).to receive(:download) { |_url, file| File.write(file, "modules:\n  puppetlabs-stdlib:\n    version: 10.2.0\n") }
      expect(install.locked(dir).keys).to eq(['puppetlabs-stdlib'])
      expect(described_class).to have_received(:download)
        .with("https://raw.githubusercontent.com/devpro/puppet-workstation/v#{described_class::VERSION}/modules.lock.yaml", File.join(dir, 'modules.lock.yaml'))
    end

    it 'downloads the package, its sha256 and its Sigstore bundle from the release' do
      install.fetch_package(dir)
      [release, release('.sha256'), release('.sigstore.json')].each do |url|
        expect(described_class).to have_received(:download).with(url, anything)
      end
    end

    it 'checks the signature of the package with cosign, when cosign is on the PATH' do
      allow(shell).to receive(:found?).with('cosign').and_return(true)
      file = install.fetch_package(dir)
      expect(shell).to have_received(:run).with('cosign', 'verify-blob-attestation', '--bundle', "#{file}.sigstore.json", *described_class::SIGNER, file)
    end

    it 'says that only the sha256 is checked, when cosign is not on the PATH' do
      install.fetch_package(dir)
      expect(shell).not_to have_received(:run)
      expect(out.string).to include("cosign is not on the PATH, so only the sha256 of #{File.basename(release)} is checked")
    end
  end

  describe '.download' do
    it 'refuses an address without https' do
      expect { described_class.download('http://forgeapi.puppet.com/v3/files/a.tar.gz', File::NULL) }.to raise_error(RuntimeError, %r{does not use https})
    end
  end
end
