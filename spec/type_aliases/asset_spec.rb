# frozen_string_literal: true

require 'spec_helper'

describe 'Workstation::Asset' do
  let(:asset) { { 'url' => 'https://example.com/v{version}/tool.tar.gz' } }

  it { is_expected.to allow_value(asset) }
  it { is_expected.to allow_value(asset.merge('url' => 'file:///tmp/tool.tar.gz')) }

  %w[tool tool.exe linux-amd64/helm a/b/c_d-1.0].each do |member|
    it { is_expected.to allow_value(asset.merge('member' => member)) }
  end

  ['', '/tool', '../tool', 'a/../tool', './tool', 'a//tool', 'a/', 'a b'].each do |member|
    it { is_expected.not_to allow_value(asset.merge('member' => member)) }
  end

  it { is_expected.not_to allow_value(asset.merge('url' => 'http://example.com/tool')) }
  it { is_expected.not_to allow_value(asset.merge('sha256' => 'a' * 64)) }
  it { is_expected.not_to allow_value({}) }
end
