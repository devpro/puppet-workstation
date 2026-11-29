# @summary describes a workstation with the base tools
class workstation::role::base {
  include workstation::profile::base
  include workstation::profile::security
}
