# team-spirit-virtax

Team Spirit's entry for the Virtax Holiday Hackathon (21 December 2026 to 2 January 2027). The project is not chosen yet: this repository holds the test bench only.

## What works
- `scripts/install-single-node.sh` installs a pinned one-server Virtax 0.1.29 cluster on a Linux host with KVM.
- `scripts/smoke-fork.sh` forks a running machine and checks that the copy carries on from memory, with a fresh machine as the control. The `fork smoke test` workflow runs it on a GitHub runner.
- `scripts/local-cluster.sh` builds a cluster on a Mac with an M3 or newer. It runs normal machines, not forks: on Apple silicon a start from a point crashes the Linux VM ([details](https://github.com/boxd-sh/virtax/issues/2030)).

## Run
```bash
scripts/install-single-node.sh        # on an x86-64 Linux server
export VIRTAX_API=$(cat ~/virtax-one/address) VIRTAX_API_KEY=$(cat ~/virtax-one/.virtax-state/api-key)
scripts/smoke-fork.sh
```
