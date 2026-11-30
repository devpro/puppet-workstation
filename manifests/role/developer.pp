# @summary describes the workstation of a developer, with the base tools and the clients of Kubernetes and of the cloud
class workstation::role::developer {
  include workstation::profile::base
  include workstation::profile::security
  include workstation::profile::kubernetes
  include workstation::profile::cloud
}
