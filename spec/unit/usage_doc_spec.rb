# frozen_string_literal: true

require 'yaml'

# checks the install of docs/usage.md against modules.lock.yaml, so that a new pin of a dependency changes the docs too
describe 'docs/usage.md' do
  let(:usage) { File.read(File.expand_path('../../docs/usage.md', __dir__)) }

  YAML.safe_load_file(File.expand_path('../../modules.lock.yaml', __dir__)).fetch('modules').each do |name, pin|
    context "with #{name} #{pin.fetch('version')}" do
      let(:archive) { "#{name}-#{pin.fetch('version')}.tar.gz" }
      let(:sha256) { pin.fetch('sha256') }

      it 'downloads the archive of the lock on Linux and on Windows' do
        expect(usage.scan("curl -fsSLO https://forgeapi.puppet.com/v3/files/#{archive}").size).to eq(2)
      end

      it 'checks the sha256 of the lock on Linux and on Windows' do
        expect(usage).to include(%(echo "#{sha256}  #{archive}" | sha256sum -c -))
        expect(usage).to include(%(certutil -hashfile #{archive} SHA256 | find "#{sha256}"))
      end

      it 'installs the archive on Linux and on Windows' do
        expect(usage.scan("puppet module install --ignore-dependencies #{archive}").size).to eq(2)
      end

      it 'names no other version' do
        expect(usage.scan(%r{#{Regexp.escape(name)}-[0-9][^ ")]*\.tar\.gz}).uniq).to eq([archive])
      end
    end
  end
end
