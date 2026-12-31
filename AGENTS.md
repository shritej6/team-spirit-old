# Working agreement for coding agents

Claude Code and Codex work on this repository at the same time. Both follow this file.

## Goal
Entry for the Virtax Holiday Hackathon. Final hand-in target: 2 January 2027, 15:30 CST (rules deadline 16:59 CST).
**The project is not decided. Do not build any idea until Shritej and Venkata choose one.** Private research is at `../virtax-hackathon/research/` (its recommendation is only a suggestion); do not copy it here.

## Before any work
1. `git fetch`, then read `docs/STATUS.md`.
2. Claim one task there with your name (`claude` or `codex`), branch and files.
3. Do not edit files that the other agent has claimed.

## Two agents, one repository
- Each agent uses its own branch (`claude/<topic>` or `codex/<topic>`) in its own git worktree, never the same checkout.
- Never force push, and never rewrite the other agent's commits.
- Changes reach `main` through a pull request. The other agent reviews it first. A person merges.
- Finish by updating `docs/STATUS.md`: what is done, how it was checked, what is next.
- The local cluster is shared. Prefix every machine, disk, point and network with your name, and remove only your own.

## Where to run
| Place | Use for | Forks |
|---|---|---|
| Local cluster on the Mac (`scripts/local-cluster.sh`) | Normal machines, images, SDK code, captures | **Never.** A start from a point crashes the VM |
| GitHub runner (`fork smoke test` workflow) | Every fork test, public proof | Yes |
| boxd machine, region `fra` (`scripts/install-single-node.sh`) | Long runs | Expected to work; not tested by us yet |

## Engineering rules
- Virtax is pinned to 0.1.29 for the cluster, `vx` and SDK. Nobody upgrades it alone.
- Report only numbers that a script in this repository produced. Keep the raw results. Mark them "nested".
- A failed test is reported as failed.
- Every feature has a test, and every safety check has a planted fault that must trip it.
- Functions up to 40 lines, files up to 500 lines.

## Never commit
`.local-cluster/`, `.virtax-state/`, API keys, org ids, or private planning notes.
