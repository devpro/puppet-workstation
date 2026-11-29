# frozen_string_literal: true

require 'voxpupuli/acceptance/spec_helper_acceptance'

Dir[File.join(__dir__, 'support', 'acceptance', '**', '*.rb')].sort.each { |file| require file }

configure_beaker(modules: :metadata) do |host|
  # creates the user that runs Puppet, because the module manages only what this user owns
  on(host, "id #{WorkstationAcceptance::USER} || useradd --create-home --shell /bin/bash #{WorkstationAcceptance::USER}")
  # puts a copy of trivy where apt installs it, so that a test can show that Puppet leaves it
  on(host, "printf '#!/bin/sh\\necho apt\\n' > /usr/bin/trivy && chmod 755 /usr/bin/trivy")
end

RSpec.configure do |c|
  # leaves the global Hiera of root, because Puppet as a user does not read it
  c.suite_hiera = false
  c.include WorkstationAcceptance
end
