# @summary describes the asset of each platform that a release of workstation::pinned_release supports
type Workstation::Release = Hash[Workstation::Platform, Workstation::Asset, 1]
