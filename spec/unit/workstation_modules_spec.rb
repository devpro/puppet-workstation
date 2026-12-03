# frozen_string_literal: true

require 'json'
require 'semantic_puppet'
require 'tempfile'
require_relative '../../rakelib/workstation_modules'

describe WorkstationModules do
  subject(:modules) { described_class.new(root) }

  let(:root) { File.expand_path('../..', __dir__) }

  describe '#package' do
    it 'builds the package with the sha256 that sha256sum checks' do
      Dir.mktmpdir('pkg') do |dir|
        file = modules.package(dir)
        expect(File.basename(file)).to match(%r{\Adevpro-workstation-\d+\.\d+\.\d+\.tar\.gz\z})
        expect(File.read("#{file}.sha256")).to eq("#{Digest::SHA256.file(file).hexdigest}  #{File.basename(file)}\n")
      end
    end
  end

  describe '#bump' do
    let(:root) { Dir.mktmpdir('workstation-bump') }
    let(:metadata) { File.join(root, 'metadata.json') }

    after { FileUtils.rm_rf(root) }

    # writes each file that names the release
    before do
      File.write(metadata, %({\n  "name": "devpro-workstation",\n  "version": "1.2.9",\n  "dependencies": []\n}\n))
      FileUtils.mkdir_p([File.join(root, 'scripts'), File.join(root, 'docs')])
      File.write(File.join(root, 'scripts', 'install.rb'), "class WorkstationInstall\n  VERSION = '1.2.9'\nend\n")
      File.write(File.join(root, 'scripts', 'install.sh'), "set -e\nversion=1.2.9\n")
      %w[README.md docs/usage.md].each { |path| File.write(File.join(root, path), docs('1.2.9')) }
    end

    def docs(version)
      "# Install\n\ncurl https://raw.githubusercontent.com/devpro/puppet-workstation/v#{version}/scripts/install.sh | bash\n" \
        "curl https://raw.githubusercontent.com/devpro/puppet-workstation/v#{version}/scripts/install.rb | ruby\n"
    end

    it 'sets the next patch version in metadata.json, the install script and the docs, and keeps the rest of each file' do
      expect(modules.bump).to eq('1.2.10')
      expect(File.read(metadata)).to eq(%({\n  "name": "devpro-workstation",\n  "version": "1.2.10",\n  "dependencies": []\n}\n))
      expect(File.read(File.join(root, 'scripts', 'install.rb'))).to eq("class WorkstationInstall\n  VERSION = '1.2.10'\nend\n")
      expect(File.read(File.join(root, 'scripts', 'install.sh'))).to eq("set -e\nversion=1.2.10\n")
      %w[README.md docs/usage.md].each { |path| expect(File.read(File.join(root, path))).to eq(docs('1.2.10')) }
    end

    it 'changes no file when one file does not name the version one time' do
      File.write(File.join(root, 'docs', 'usage.md'), "# Install\n")
      expect { modules.bump }.to raise_error(RuntimeError, %r{docs/usage.md has /v1.2.9/scripts/install.sh 0 times})
      expect(File.read(metadata)).to include('"version": "1.2.9"')
    end

    it 'refuses a version that is not major.minor.patch' do
      File.write(metadata, %({ "version": "1.2.0-rc1" }\n))
      expect { modules.bump }.to raise_error(RuntimeError, %r{not major.minor.patch})
    end
  end

  describe '#verify' do
    let(:file) do
      Tempfile.create('module').tap do |io|
        io.write('archive')
        io.close
      end
    end

    after { File.delete(file.path) }

    it 'accepts the file of the sha256' do
      expect { modules.verify(file.path, Digest::SHA256.hexdigest('archive')) }.not_to raise_error
    end

    it 'refuses another file' do
      expect { modules.verify(file.path, '0' * 64) }.to raise_error(RuntimeError, %r{has the sha256 [0-9a-f]{64}, and modules.lock.yaml gives 0{64}})
    end
  end

  describe '#locked' do
    let(:metadata) { JSON.parse(File.read(File.join(root, 'metadata.json'))) }
    let(:fixtures) { YAML.safe_load_file(File.join(root, '.fixtures.yml')).dig('fixtures', 'forge_modules') }

    it 'gives each dependency of metadata.json' do
      expect(modules.locked.keys).to match_array(metadata['dependencies'].map { |dependency| dependency['name'].tr('/', '-') })
    end

    it 'gives versions that metadata.json accepts' do
      metadata['dependencies'].each do |dependency|
        version = modules.locked.fetch(dependency['name'].tr('/', '-')).fetch('version')
        range = SemanticPuppet::VersionRange.parse(dependency['version_requirement'])
        expect(range).to include(SemanticPuppet::Version.parse(version)), "#{dependency['name']} #{version}"
      end
    end

    it 'gives the versions of .fixtures.yml, so that the tests use the modules of a run' do
      expect(fixtures.values.to_h { |fixture| [fixture['repo'].tr('/', '-'), fixture['ref']] })
        .to eq(modules.locked.transform_values { |pin| pin['version'] })
    end

    it 'gives a sha256 for each module' do
      expect(modules.locked.values.map { |pin| pin['sha256'] }).to all(match(%r{\A[0-9a-f]{64}\z}))
    end
  end
end
