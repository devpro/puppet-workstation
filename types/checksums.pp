# @summary describes the sha256 of the asset of each platform, for each version of a release that the module knows
type Workstation::Checksums = Hash[Workstation::Version, Hash[Workstation::Platform, Pattern[/\A[0-9a-f]{64}\z/], 1], 1]
