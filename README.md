# virtax-ci-test

Checks whether [virtax](https://github.com/boxd-sh/virtax) installs and runs a machine on a GitHub-hosted runner.

The workflow checks KVM and the kernel, installs a single-node cluster on the runner, starts one busybox machine and runs a command in it. Run it from the Actions tab, or locally on a disposable Linux VM with `./test.sh`.
