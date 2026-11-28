# frozen_string_literal: true

# gives the home folder of the user that runs Puppet, so that the data can put the tools there
Facter.add(:user_home) do
  setcode { Dir.home }
end
