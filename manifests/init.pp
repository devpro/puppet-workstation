# @summary applies the role of the machine
#
# The role comes from Hiera, so that each machine chooses it in its own data, outside this module.
#
# @param role
#   the class of the role, for example workstation::role::base
class workstation (
  String[1] $role,
) {
  include $role
}
