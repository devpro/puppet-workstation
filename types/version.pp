# @summary describes the version of a release, which becomes a folder of the cache
#
# Refuses a slash and a leading dot, so that a version never names a folder outside the cache.
type Workstation::Version = Pattern[/\A[0-9A-Za-z][0-9A-Za-z.+_-]*\z/]
