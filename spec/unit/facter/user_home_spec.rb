# frozen_string_literal: true

require 'spec_helper'

describe 'user_home' do
  before do
    Facter.clear
    load File.expand_path('../../../lib/facter/user_home.rb', __dir__)
  end

  it 'gives the home folder of the user' do
    expect(Facter.fact(:user_home).value).to eq(Dir.home)
  end
end
