# frozen_string_literal: true

require 'voxpupuli/test/rake'

# loads the acceptance tasks only with the gems of the group system_tests, so that a machine without Docker still runs the other tasks
begin
  require 'voxpupuli/acceptance/rake'
rescue LoadError
  nil
end
