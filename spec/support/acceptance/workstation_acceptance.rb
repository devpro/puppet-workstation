# frozen_string_literal: true

require 'json'
require 'securerandom'
require 'shellwords'
require 'yaml'

# runs Puppet as a user without root access, as on a workstation, with the exit codes that apply_manifest checks
module WorkstationAcceptance
  USER = 'developer'
  HOME = "/home/#{USER}"
  BIN_DIR = "#{HOME}/.local/bin"
  # gives the folder where install_local_module_on puts the module and its dependencies
  MODULE_PATH = '/etc/puppetlabs/code/environments/production/modules'

  # runs a command with the login shell of the user, so that HOME is the one of the user
  def on_user(command, **options)
    on(default, "runuser --login #{USER} --command #{Shellwords.escape(command)}", **options)
  end

  # writes a file that the user can read
  def create_user_file(path, content)
    create_remote_file(default, path, content)
    on(default, "chown #{USER}: #{Shellwords.escape(path)}")
  end

  # applies a manifest as the user, and checks the detailed exit code as apply_manifest does
  def apply_as_user(manifest, catch_changes: false, expect_failures: false, hiera_config: nil, facts: {})
    path = "/tmp/manifest-#{SecureRandom.hex(8)}.pp"
    create_user_file(path, manifest)
    codes = if expect_failures
              [1, 4, 6]
            elsif catch_changes
              [0]
            else
              [0, 2]
            end
    command = facts.map { |name, value| "FACTER_#{name}=#{Shellwords.escape(value)}" }
    command += %w[/opt/puppetlabs/bin/puppet apply --detailed-exitcodes --color=false --modulepath] + [MODULE_PATH]
    command += ['--hiera_config', hiera_config] if hiera_config
    on_user((command + [path]).join(' '), acceptable_exit_codes: codes)
  end

  # makes a new folder of the user, so that a test starts from an empty cache
  def user_temp_dir
    on_user('mktemp -d').stdout.strip
  end

  # gives the sha256 of a file of the host
  def sha256_of(path)
    on(default, "sha256sum #{Shellwords.escape(path)}").stdout.split.first
  end

  # gives the fact workstation_sha256 of the user
  def sha256_fact
    fact = on_user("/opt/puppetlabs/bin/puppet facts show workstation_sha256 --render-as json --modulepath #{MODULE_PATH}")
    JSON.parse(fact.stdout).fetch('workstation_sha256')
  end

  # gives the data of the module of the clone, which is the reviewed data that the tests compare with
  def module_data
    YAML.load_file(File.expand_path('../../../data/common.yaml', __dir__))
  end
end
