# frozen_string_literal: true

require 'spec_helper'

describe 'Workstation::Version' do
  %w[0.76.2 3.1.6 1.0.0-rc.1 2.0+build].each do |version|
    it { is_expected.to allow_value(version) }
  end

  ['', '.', '..', '../1.0', '1.0/..', '/1.0', '1.0 2'].each do |version|
    it { is_expected.not_to allow_value(version) }
  end
end
