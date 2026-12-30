# Security policy

Please **do not open a public issue, discussion or pull request** for a security problem, here or in the projects below.

## Where to report

| The problem is | Report it to |
|---|---|
| in this expansion: the SDOS code (`glue.cpp`, `command.c`), the build scripts, the examples | us, privately |
| in Java, but **only on SDOS** | us, privately |
| in OpenJDK on other systems too | the [OpenJDK Vulnerability Group](https://openjdk.org/groups/vulnerability/report), by e-mail |
| in another project, such as libffi, without SDOS too | the maintainers of that project |
| in SDOS itself, without Java | [SDOS](https://github.com/SuperDiamondOS/SDOS/security) |

If you are not sure whether it is only on SDOS, report it to us.

If OpenJDK already has a fix and this expansion does not work with the version that has it, please tell us too.

## Reporting to us

Use GitHub's Private Vulnerability Reporting:

1. Open the [Security tab](https://github.com/SuperDiamondOS/src-expansion-openjdk/security) of this repository.
2. Choose **Report a vulnerability**, or go straight to the
   [form](https://github.com/SuperDiamondOS/src-expansion-openjdk/security/advisories/new).

Only the maintainers and you can see the report. You need a GitHub account.

It helps to include:

- what an attacker can do, and what they need for it (a class or jar file, a picture, the network);
- the steps or a small program that shows it, and whether the same Java version does it on another system;
- the Java version (`JAVA -version`), the commits of this repository and of SDOS, and whether it was QEMU or a
  real computer;
- the error or a log, if there is one. Remove passwords and other private data first.

This is a hobby project, so there is no promised response time and no reward for reports. Please give us time to fix
the problem before you publish it.

## Supported versions

Only the newest state of the `master` branch gets fixes, built with the newest release of Java 21.
