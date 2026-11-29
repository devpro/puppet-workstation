# frozen_string_literal: true

require_relative 'workstation_modules'

namespace :modules do
  desc 'Install in .vendor/modules the modules of modules.lock.yaml, after a check of each sha256, then this module'
  task :install do
    WorkstationModules.new(File.expand_path('..', __dir__)).install
  end

  desc 'Build the package of this module in pkg, with its sha256, for a release'
  task :package do
    puts WorkstationModules.new(File.expand_path('..', __dir__)).package
  end

  desc 'Install this module again in .vendor/modules, from its package'
  task :refresh do
    WorkstationModules.new(File.expand_path('..', __dir__)).refresh
  end
end
