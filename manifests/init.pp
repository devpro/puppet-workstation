# @summary applies the role of the machine, or the profiles that its data gives
#
# The role comes from Hiera, so that each machine chooses it in its own data, outside this module.
# A list of profiles replaces the role, so that a tool such as chade can choose the groups of tools of a machine.
# The base profile always comes with the profiles, because the others install into its folders.
#
# @param role
#   the class of the role, for example workstation::role::base
# @param profiles
#   the names of the profiles, for example base and security, which replace the role when given
class workstation (
  String[1] $role,
  Optional[Array[Pattern[/\A[a-z][a-z0-9_]*\z/]]] $profiles = undef,
) {
  if $profiles =~ Undef {
    include $role
  } else {
    $profiles.each |$name| {
      unless defined("workstation::profile::${name}") {
        fail("workstation has no profile ${name}")
      }
    }
    include workstation::profile::base
    $profiles.each |$name| {
      include "workstation::profile::${name}"
    }
  }
}
