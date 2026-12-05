# 0034. A home emptyDir for pods that run under an assigned UID

Date: 2026-12-02
PR: https://github.com/n8n-io/n8n-hosting/pull/316

## Context

OpenShift's default `restricted-v2` SCC runs each pod under a UID from the namespace's range, and rejects the chart's pinned 1000. Removing the pinned IDs from `podSecurityContext.shared` gets the pods admitted, but n8n then exits. The assigned UID has no entry in the image's `/etc/passwd`, so `HOME` is `/` and n8n tries to create `/.n8n`. npm, which n8n runs to install community nodes, tries to create its cache at `/.npm`. The image's `/home/node` belongs to UID 1000, so the assigned UID cannot write there either. Main's data volume covers only `/home/node/.n8n`, and workers and webhook processors have no volume there.

A writable `/home/node` and `N8N_USER_FOLDER=/home/node` fix this, and users could set both through `extraVolumes`, `extraVolumeMounts` and `env.shared`. `extraVolumes` is one list for every pod and belongs to the user, so a user with volumes of their own has to merge the home directory's volume into it by hand, and n8n exits at startup if it is missing.

## Decision

The chart has a `homeEmptyDir` option, off by default. When enabled, it mounts an emptyDir at `/home/node` on the main, worker and webhook-processor containers, and sets `N8N_USER_FOLDER` to `/home/node` and `npm_config_cache` to `/home/node/.npm` as chart-computed variables. It leaves `HOME` alone, because n8n expands `~` in its file-access settings and git reads its global config from there. `homeEmptyDir.sizeLimit` and `homeEmptyDir.medium` pass through to the emptyDir.

The name says what the option renders, so it does not read as persistence for the home directory, and it does not name the platform that needs it. It sits under DESIGN.md's "Portable primitives with portable defaults": nothing in `templates/` names OpenShift, and the OpenShift settings live in `examples/openshift.yaml`. It does not change `podSecurityContext`, because the pinned IDs already have one place to set them.

The task-runner sidecar is a different image with its own user, and does not get the volume.

## Consequences

- An OpenShift install sets the three ID nulls and `homeEmptyDir.enabled`. `extraVolumes` stays the user's.
- The render fails when `homeEmptyDir.enabled` is set with an `extraVolumeMounts` entry at `/home/node`, or an `extraVolumes` entry named `home`. This follows "One place to set anything, and a defined winner".
- `N8N_USER_FOLDER` and `npm_config_cache` follow the rule for every chart-computed variable: `env` cannot set them, and `chartEnvOverrides.shared` can replace them.
- Files in the home directory outside `/home/node/.n8n` are lost when the pod is deleted or rescheduled. Main's data volume, and so `persistence`, is unchanged.
- The `helm test` pod takes the `shared` pod and container security contexts, so it is admitted wherever the n8n pods are.
- A wider OpenShift mode can come later as an additive option that turns these settings on together.
