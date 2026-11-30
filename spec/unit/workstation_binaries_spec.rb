# frozen_string_literal: true

require 'digest'
require 'fileutils'
require 'rubygems/package'
require 'tempfile'
require 'tmpdir'
require 'yaml'
require 'zlib'
require_relative '../../rakelib/workstation_binaries'

describe WorkstationBinaries do
  subject(:binaries) { described_class.new(root) }

  let(:root) { File.expand_path('../..', __dir__) }

  # writes a gzipped tar archive with one member in pure Ruby, so that the spec runs on Linux and on Windows
  def write_tar_gz(path, member, content)
    Zlib::GzipWriter.open(path) do |gzip|
      Gem::Package::TarWriter.new(gzip) do |tar|
        tar.add_file_simple(member, 0o755, content.bytesize) { |io| io.write(content) }
      end
    end
  end

  def write_data(dir, data)
    FileUtils.mkdir_p(File.join(dir, 'data'))
    File.write(File.join(dir, 'data', 'common.yaml'), data.to_yaml)
  end

  describe '#missing' do
    it 'finds no missing binary sha256 in the data of the module' do
      expect(binaries.missing).to eq([])
    end

    context 'with archives that lack a binary sha256' do
      let(:root) { Dir.mktmpdir('workstation-binaries') }
      let(:archive_sha256) { 'a' * 64 }
      let(:known_sha256) { 'b' * 64 }
      let(:trivy_sha256) { 'c' * 64 }

      before do
        write_data(
          root,
          'workstation::profile::kubernetes::releases' => {
            'helm' => {
              'linux-amd64' => { 'url' => 'https://example.com/helm-v{version}.tar.gz', 'member' => 'linux-amd64/helm' },
              'linux-arm64' => { 'url' => 'https://example.com/helm-v{version}-arm64.tar.gz', 'member' => 'linux-arm64/helm' },
            },
            'kubectl' => {
              'linux-amd64' => { 'url' => 'https://example.com/v{version}/kubectl' },
            },
          },
          'workstation::profile::security::trivy_assets' => {
            'linux-amd64' => { 'url' => 'https://example.com/v{version}/trivy_{version}.tar.gz', 'member' => 'trivy' },
          },
          'workstation::checksums' => {
            'helm' => { '3.22.1' => { 'linux-amd64' => archive_sha256, 'linux-arm64' => known_sha256 } },
            'kubectl' => { '1.37.3' => { 'linux-amd64' => 'd' * 64 } },
            'trivy' => { '0.76.2' => { 'linux-amd64' => trivy_sha256 } },
          },
          'workstation::binary_checksums' => {
            'helm' => { '3.22.1' => { 'linux-arm64' => 'e' * 64 } },
          },
        )
      end

      after { FileUtils.rm_rf(root) }

      it 'lists only the archives that lack a binary sha256, with the version in the URL' do
        expect(binaries.missing).to eq(
          [
            ['helm', '3.22.1', 'linux-amd64', 'https://example.com/helm-v3.22.1.tar.gz', 'linux-amd64/helm', archive_sha256],
            ['trivy', '0.76.2', 'linux-amd64', 'https://example.com/v0.76.2/trivy_0.76.2.tar.gz', 'trivy', trivy_sha256],
          ],
        )
      end
    end
  end

  describe '#verify' do
    let(:file) do
      Tempfile.create('archive').tap do |io|
        io.write('archive')
        io.close
      end
    end

    after { File.delete(file.path) }

    it 'accepts the archive of the sha256' do
      expect { binaries.verify(file.path, Digest::SHA256.hexdigest('archive')) }.not_to raise_error
    end

    it 'refuses another archive' do
      expect { binaries.verify(file.path, '0' * 64) }.to raise_error(
        RuntimeError, %r{has the sha256 [0-9a-f]{64}, and workstation::checksums gives 0{64}}
      )
    end
  end

  describe '#compute' do
    let(:root) { Dir.mktmpdir('workstation-binaries') }
    let(:archive) { File.join(root, 'helm-v3.22.1.tar.gz') }
    let(:content) { "binary-content\n" }
    let(:modules) { instance_double(WorkstationModules) }

    before do
      write_tar_gz(archive, 'linux-amd64/helm', content)
      allow(WorkstationModules).to receive(:new).with(root).and_return(modules)
      allow(modules).to receive(:download) { |_url, destination| FileUtils.cp(archive, destination) }
    end

    after { FileUtils.rm_rf(root) }

    it 'checks the archive and gives the sha256 of its binary' do
      write_data(
        root,
        'workstation::profile::kubernetes::releases' => {
          'helm' => { 'linux-amd64' => { 'url' => 'https://example.com/helm-v{version}.tar.gz', 'member' => 'linux-amd64/helm' } },
        },
        'workstation::profile::security::trivy_assets' => {},
        'workstation::checksums' => {
          'helm' => { '3.22.1' => { 'linux-amd64' => Digest::SHA256.file(archive).hexdigest } },
        },
      )
      result = nil
      expect { result = binaries.compute }.to output("helm 3.22.1 linux-amd64\n").to_stderr
      expect(result).to eq('helm' => { '3.22.1' => { 'linux-amd64' => Digest::SHA256.hexdigest(content) } })
    end

    it 'refuses an archive whose sha256 differs from workstation::checksums' do
      write_data(
        root,
        'workstation::profile::kubernetes::releases' => {
          'helm' => { 'linux-amd64' => { 'url' => 'https://example.com/helm-v{version}.tar.gz', 'member' => 'linux-amd64/helm' } },
        },
        'workstation::profile::security::trivy_assets' => {},
        'workstation::checksums' => {
          'helm' => { '3.22.1' => { 'linux-amd64' => '0' * 64 } },
        },
      )
      expect { binaries.compute }.to output("helm 3.22.1 linux-amd64\n").to_stderr.and raise_error(RuntimeError, %r{workstation::checksums gives 0{64}})
    end
  end

  # stubs the platform and system, so that the spec checks the command of each platform on Linux and on Windows
  describe '#extract' do
    # uses an instance that is not the subject, because the spec stubs its system
    let(:extractor) { described_class.new(root) }

    before do
      allow(extractor).to receive(:system)
      allow(ENV).to receive(:fetch).and_call_original
      allow(ENV).to receive(:fetch).with('SystemRoot', 'C:/Windows').and_return('C:\\WINDOWS')
    end

    context 'on Windows' do
      before { allow(Gem).to receive(:win_platform?).and_return(true) }

      it 'uses the tar of System32, also for a zip file' do
        extractor.send(:extract, 'C:/tmp/trivy.zip', 'trivy.exe', 'C:/tmp/extract')
        expect(extractor).to have_received(:system).with(
          'C:\\WINDOWS/System32/tar.exe', '-xf', 'C:/tmp/trivy.zip', '-C', 'C:/tmp/extract', 'trivy.exe', exception: true
        )
      end
    end

    context 'on Linux' do
      before { allow(Gem).to receive(:win_platform?).and_return(false) }

      it 'uses unzip for a zip file' do
        extractor.send(:extract, '/tmp/trivy.zip', 'trivy.exe', '/tmp/extract')
        expect(extractor).to have_received(:system).with('unzip', '-o', '-q', '/tmp/trivy.zip', 'trivy.exe', '-d', '/tmp/extract', exception: true)
      end

      it 'uses tar for a tar.gz file' do
        extractor.send(:extract, '/tmp/trivy.tar.gz', 'trivy', '/tmp/extract')
        expect(extractor).to have_received(:system).with('tar', '-xf', '/tmp/trivy.tar.gz', '-C', '/tmp/extract', 'trivy', exception: true)
      end
    end
  end
end
