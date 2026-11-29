# frozen_string_literal: true

require_relative 'workstation_modules'

namespace :modules do
  desc 'Install in .vendor/modules the modules of modules.lock.yaml, after a check of each sha256, then this module'
  task :install do
    WorkstationModules.new(File.expand_path('..', __dir__)).install
  end

  desc 'Install this module again in .vendor/modules, from its package'
  task :refresh do
    WorkstationModules.new(File.expand_path('..', __dir__)).refresh
  end
end
