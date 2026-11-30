# @summary gives the command of an exec resource, without a shell
#
# Gives the arguments as an array on Linux, so that Puppet runs the program with no shell.
# Windows takes only a string, so each argument is quoted, and an argument with a quote or a final backslash is refused,
# because Windows would read it as another argument.
#
# @param arguments
#   the program, with its full path, and its arguments
#
# @return [Variant[String[1], Array[String[1], 1]]]
#   the command for the command parameter of exec
function workstation::command(Array[String[1], 1] $arguments) >> Variant[String[1], Array[String[1], 1]] {
  if $facts['os']['family'] == 'windows' {
    $arguments.each |$argument| {
      if $argument =~ /"|\\\z/ {
        fail("workstation cannot give the argument ${argument} to a program on Windows")
      }
    }
    $arguments.map |$argument| { "\"${argument}\"" }.join(' ')
  } else {
    $arguments
  }
}
