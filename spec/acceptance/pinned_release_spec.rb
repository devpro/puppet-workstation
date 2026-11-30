# frozen_string_literal: true

require 'spec_helper_acceptance'

describe 'workstation::pinned_release' do
  def bin_dir
    WorkstationAcceptance::BIN_DIR
  end

  # gives the files of the release, which the tests serve as local files
  def files
    "#{WorkstationAcceptance::HOME}/pinned"
  end

  def cache
    "#{WorkstationAcceptance::HOME}/.cache/workstation/pinned-tool/1.0.0"
  end

  # gives a release with an archive that has the binary in a folder, as the archives of helm, and a raw binary,
  # with the folders of the base profile, and without its releases, so that the test downloads nothing
  def manifest(archive_sha256, raw_sha256, binary_sha256)
    <<~PUPPET
      class { 'workstation::profile::base':
        releases => {},
      }
      workstation::pinned_release { 'pinned-tool':
        version          => '1.0.0',
        assets           => {
          'linux-amd64' => { 'url' => 'file://#{files}/pinned-tool-v{version}.tar.gz', 'member' => 'linux-amd64/pinned-tool' },
          'linux-arm64' => { 'url' => 'file://#{files}/pinned-tool-v{version}.tar.gz', 'member' => 'linux-amd64/pinned-tool' },
        },
        checksums        => { '1.0.0' => { 'linux-amd64' => '#{archive_sha256}', 'linux-arm64' => '#{archive_sha256}' } },
        binary_checksums => { '1.0.0' => { 'linux-amd64' => '#{binary_sha256}', 'linux-arm64' => '#{binary_sha256}' } },
        bin_dir          => lookup('workstation::bin_dir'),
        cache_dir        => lookup('workstation::cache_dir'),
      }
      workstation::pinned_release { 'pinned-raw':
        version   => '1.0.0',
        assets    => {
          'linux-amd64' => { 'url' => 'file://#{files}/pinned-raw' },
          'linux-arm64' => { 'url' => 'file://#{files}/pinned-raw' },
        },
        checksums => { '1.0.0' => { 'linux-amd64' => '#{raw_sha256}', 'linux-arm64' => '#{raw_sha256}' } },
        bin_dir   => lookup('workstation::bin_dir'),
        cache_dir => lookup('workstation::cache_dir'),
      }
    PUPPET
  end

  archive_sha256 = nil
  raw_sha256 = nil
  binary_sha256 = nil

  before(:all) do
    on_user(<<~SHELL)
      set -e
      mkdir -p #{files}/linux-amd64
      printf '#!/bin/sh\\necho pinned-tool 1.0.0\\n' > #{files}/linux-amd64/pinned-tool
      printf '#!/bin/sh\\necho pinned-raw 1.0.0\\n' > #{files}/pinned-raw
      chmod 755 #{files}/linux-amd64/pinned-tool
      tar -czf #{files}/pinned-tool-v1.0.0.tar.gz -C #{files} linux-amd64/pinned-tool
    SHELL
    archive_sha256 = sha256_of("#{files}/pinned-tool-v1.0.0.tar.gz")
    raw_sha256 = sha256_of("#{files}/pinned-raw")
    binary_sha256 = sha256_of("#{files}/linux-amd64/pinned-tool")
  end

  it 'installs the binaries with the sha256 of the data, a second run without changes' do
    apply_as_user(manifest(archive_sha256, raw_sha256, binary_sha256))
    apply_as_user(manifest(archive_sha256, raw_sha256, binary_sha256), catch_changes: true)
    expect(on_user("#{bin_dir}/pinned-tool").stdout).to eq("pinned-tool 1.0.0\n")
    expect(on_user("#{bin_dir}/pinned-raw").stdout).to eq("pinned-raw 1.0.0\n")
  end

  it 'replaces the archive, the binary of the cache and the binaries of the folder of the tools when they changed' do
    tampered = ["#{cache}/pinned-tool-v1.0.0.tar.gz", "#{cache}/extract/linux-amd64/pinned-tool", "#{bin_dir}/pinned-tool", "#{bin_dir}/pinned-raw"]
    on_user(tampered.map { |path| "printf '#!/bin/sh\\necho tampered\\n' > #{path}" }.join(' && '))
    apply_as_user(manifest(archive_sha256, raw_sha256, binary_sha256))
    apply_as_user(manifest(archive_sha256, raw_sha256, binary_sha256), catch_changes: true)
    expect(tampered.map { |path| sha256_of(path) }).to eq([archive_sha256, binary_sha256, binary_sha256, raw_sha256])
    expect(on_user("#{bin_dir}/pinned-tool").stdout).to eq("pinned-tool 1.0.0\n")
  end

  it 'stops at the copy when the binary of a right archive is not the one of the data, and keeps the binaries' do
    zero = '0' * 64
    binaries = on(default, "sha256sum #{bin_dir}/pinned-tool #{bin_dir}/pinned-raw").stdout
    result = apply_as_user(manifest(archive_sha256, raw_sha256, zero), expect_failures: true)
    expect(result.output).to include("File written to disk did not match desired checksum; discarding changes ({sha256}#{binary_sha256} vs {sha256}#{zero})")
    expect(on(default, "sha256sum #{bin_dir}/pinned-tool #{bin_dir}/pinned-raw").stdout).to eq(binaries)
  end

  it 'stops at the download with another sha256, and keeps the binaries' do
    zero = '0' * 64
    binaries = on(default, "sha256sum #{bin_dir}/pinned-tool #{bin_dir}/pinned-raw").stdout
    on_user("rm -rf #{WorkstationAcceptance::HOME}/.cache/workstation/pinned-tool")
    result = apply_as_user(manifest(zero, zero, binary_sha256), expect_failures: true)
    expect(result.output).to include("Download file checksum mismatch (expected: #{zero} actual: #{archive_sha256})")
    expect(result.output).to include('Exec[extract pinned-tool 1.0.0]: Skipping because of failed dependencies')
    expect(result.output).to include("File written to disk did not match desired checksum; discarding changes ({sha256}#{raw_sha256} vs {sha256}#{zero})")
    expect(on(default, "sha256sum #{bin_dir}/pinned-tool #{bin_dir}/pinned-raw").stdout).to eq(binaries)
  end
end
