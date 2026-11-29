# frozen_string_literal: true

source 'https://rubygems.org'

gem 'openvox', '~> 8.34'
gem 'voxpupuli-test', '~> 15.0'
# Keeps json 2, because jgrep, which facterdb uses to find the facts of a system, calls JSON.create_id=, removed in json 3.
gem 'json', '~> 2.21'
# Installs ffi, because openvox loads it on Windows, and the openvox gem of x64-mingw-ucrt, the platform of Ruby on Windows, does not depend on it.
gem 'ffi', '~> 1.17'
# Builds the package of this module, which task install puts in .vendor/modules
gem 'puppet-modulebuilder', '~> 2.1'

group :system_tests do
  gem 'voxpupuli-acceptance', '~> 4.4', require: false
end
