# puppet-workstation

Puppet module to manage a workstation.

A machine has one role, `workstation::role`, given by its own Hiera data.
A role includes profiles, and a profile installs tools.
Puppet runs as the user, and installs the tools in the home of the user, without root access.
