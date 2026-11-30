# @summary describes the file of a release for one platform
#
# The URL gives {version} for the version of the release.
# The member is the path of the binary in the archive, and a raw binary has no member.
# Refuses a member with a leading slash or a dot folder, so that the extraction never writes outside its folder.
type Workstation::Asset = Struct[{
  url              => Pattern[/\A(https|file):\/\/\S+\z/],
  Optional[member] => Pattern[/\A[0-9A-Za-z][0-9A-Za-z._-]*(\/[0-9A-Za-z][0-9A-Za-z._-]*)*\z/],
}]
