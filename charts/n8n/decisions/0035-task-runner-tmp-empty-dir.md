# 0035. A /tmp emptyDir for the task-runner sidecar

Date: 2026-12-21
PR: https://github.com/n8n-io/n8n-hosting/pull/331

## Context

n8n's task-runner hardening guide recommends a read-only root filesystem for the runner, with an emptyDir at `/tmp`. `containerSecurityContext.taskRunner` sets the read-only root, but no value mounts a volume into the task-runner sidecar. `extraVolumeMounts` reaches only the n8n containers, and 0034 leaves the sidecar out of `homeEmptyDir`.

The Python runner starts each task through a `multiprocessing` forkserver, which needs a writable temporary directory. With a read-only root, every Python Code node fails with `Task subprocess exited with code -1`. JavaScript Code nodes run without one. Pointing `TMPDIR` at another writable path does not help on its own. The launcher passes the Python runner only the variables its config allows, and `TMPDIR` is not one of them. Allowing it takes a `taskRunners.customConfig`, which then has to follow every runner release.

## Decision

The chart has a `taskRunners.tmpEmptyDir` option, off by default. When enabled, each pod that carries the sidecar gets an emptyDir named `task-runner-tmp`, mounted at `/tmp` in the `task-runner` container only. That is the main pod in standalone mode and the worker pods in queue mode. `sizeLimit` and `medium` pass through to the emptyDir, as for `homeEmptyDir`.

It sits under DESIGN.md's "Consumable as a subchart without a fork": a hardened runner should not need a patched template. It is a named option rather than a mount list for the sidecar, so the one path the runner needs is documented next to the read-only root. A mount list can come later as an additive option.

The default is off, so today's render does not change and pods do not roll. The render does not fail when the runner's root is read-only and the option is off. Installs that run only JavaScript Code nodes work that way today, and failing them would be a breaking change.

## Consequences

- A hardened install sets `readOnlyRootFilesystem` in `containerSecurityContext.taskRunner` or `shared`, and `taskRunners.tmpEmptyDir.enabled`.
- The render fails when `tmpEmptyDir` is enabled with an `extraVolumes` entry named `task-runner-tmp`. This follows "One place to set anything, and a defined winner".
- Files in `/tmp` are lost when the pod is deleted or rescheduled. With `medium: Memory`, they count against the sidecar's memory limit.
- A read-only runner root without the option still breaks Python Code nodes, and only the README says so. Turning the option on by default, or failing that combination, belongs on a major.
