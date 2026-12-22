# Changelog

## [Unreleased]

### Added

* Share environment variables and imports through `sharedEnvironment`. Each workload family opts in separately for main and init containers with `inheritSharedEnvironment`. Existing `generic` keys remain untouched. Adapted from [#153](https://github.com/nixys/nxs-universal-chart/pull/153) by @rift0nix.

## [3.2.6] - December 22, 2026

### Added

* Set `enableServiceLinks` on individual workloads, workload families or `generic`. Explicit `false` takes precedence over inherited defaults. ([#146](https://github.com/nixys/nxs-universal-chart/pull/146), by @movergan)
* Use maps keyed by volume name for `volumes` and `extraVolumes`, or by mount path for `volumeMounts`. Lists keep their order. ([#152](https://github.com/nixys/nxs-universal-chart/pull/152), by @rift0nix)
* Configure `restartPolicy`, `terminationMessagePath` and `terminationMessagePolicy` on main and init containers. ([#154](https://github.com/nixys/nxs-universal-chart/pull/154), by @rift0nix) ([#156](https://github.com/nixys/nxs-universal-chart/pull/156), by @rift0nix)

### Fixed

* Restore `podManagementPolicy` for StatefulSets. ([#145](https://github.com/nixys/nxs-universal-chart/pull/145), by @rift0nix)
* Evaluate Helm expressions in workload and generic tolerations. ([#147](https://github.com/nixys/nxs-universal-chart/pull/147), by @rift0nix)
* Render a single Pod `restartPolicy` for Jobs, CronJobs and Helm hook Jobs, defaulting to `Never`. ([#149](https://github.com/nixys/nxs-universal-chart/pull/149), by @movergan)
* Quote wildcard Ingress hosts and derive the default TLS Secret name from the resolved Ingress name. ([#150](https://github.com/nixys/nxs-universal-chart/pull/150), by @rift0nix)
* Restore replica defaults from `deploymentsGeneral` and `statefulSetsGeneral`. Explicit zero is preserved and chart-managed HPA targets omit `spec.replicas`. ([#151](https://github.com/nixys/nxs-universal-chart/pull/151), by @rift0nix)

### Upgrade notes

* Check previously ignored settings before upgrading. An existing StatefulSet cannot change its pod management policy. For external autoscalers, omit replica counts at both levels.
* Use container restart policies only on clusters that support them for the selected container type. Pod restart policies remain independent.
* Custom templates reading `generic.volumes`, `generic.extraVolumes` or `generic.volumeMounts` should handle missing keys. These fields no longer default to empty lists.

## [3.2.5] - November 27, 2026

### Added

* `env` accepts maps keyed by variable name in containers, init containers, and workload-family defaults. Layered values files can override strings and remove variables with `null`. Kubernetes-style lists remain supported. ([#140](https://github.com/nixys/nxs-universal-chart/pull/140), by @rift0nix)

### Fixed

* Services now render configured `externalIPs` when `type` is omitted. Kubernetes applies its default type of `ClusterIP`. ([#141](https://github.com/nixys/nxs-universal-chart/pull/141), by @rift0nix)

## [3.2.4] - November 13, 2026
### Added
* `generic.useDefaultSelectorLabels` (default `true`). When set to `false`, `app.kubernetes.io/name` and `app.kubernetes.io/instance` are omitted from selectors of Deployments, StatefulSets, DaemonSets, Services (including the generated StatefulSet governing Service), PDBs and predefined pod affinity presets, and selectors are built from `generic.extraSelectorLabels` and resource-level `extraSelectorLabels`. This allows adopting existing workloads whose immutable selectors do not match the chart defaults. Pods and resource metadata keep the standard labels. Rendering fails with a clear error when a selector would be empty ([#136](https://github.com/nixys/nxs-universal-chart/pull/136), by @rift0nix)
* `pdbs.<name>.unhealthyPodEvictionPolicy` is passed through to PodDisruptionBudget `spec.unhealthyPodEvictionPolicy` (`IfHealthyBudget` or `AlwaysAllow`), so running but not Ready pods no longer have to block node drains. Omitted when unset. Rendering fails with a clear error when it is set and the cluster only supports `policy/v1beta1`. The field is honored by Kubernetes 1.27+ (beta, enabled by default; GA in 1.31) ([#137](https://github.com/nixys/nxs-universal-chart/pull/137), by @pkieszcz)

### Changed
* `extraSelectorLabels` keys that match a standard label (`app.kubernetes.io/name`, `app.kubernetes.io/instance`) now override its value instead of rendering a duplicate key. Labels in selectors and pod templates are rendered in alphabetical order; with default values the rendered objects are otherwise unchanged

### Upgrade notes
* Selectors of existing Deployments, StatefulSets and DaemonSets are immutable. Toggling `generic.useDefaultSelectorLabels` (or changing `extraSelectorLabels`) on a live release fails for them while Services and PDBs may already be updated; use `--rollback-on-failure` (`--atomic` in Helm 3) or recreate the workloads. Selectors without `app.kubernetes.io/instance` can overlap with other releases in the same namespace

## [3.2.3] - October 14, 2026
### Changed
* Rotated the cosign key that signs the chart and its `nuc-*` subcharts. `artifacthub.io/signKey` now points to fingerprint `6DC59A12500AE4BA79BE0CE5552634D6847EB0CF3C05D3751183F57D27A1E7AC`; the public key is served at https://registry.nixys.io/signkey/cosign.pub. Releases signed before 3.2.3 must be verified with the previous key
* `nuc-*` dependencies bumped to patch releases signed with the new key. The subchart templates are unchanged, except that `nuc-native-gateway` drops `sessionPersistence.idleTimeout` from its example values (the field was removed in Gateway API 1.6)
* CI and smoke tests pin the `datreeio/CRDs-catalog` commit used by kubeconform instead of following `main`

## [3.2.2] - September 22, 2026
### Added
* `hpas.<name>.behavior` is passed through to Kubernetes HPA `spec.behavior` (scale-up/scale-down stabilization windows and policies). Omitted when unset. Rendering fails with a clear error when `behavior` is combined with an `apiVersion` other than `autoscaling/v2` or `autoscaling/v2beta2` ([#129](https://github.com/nixys/nxs-universal-chart/pull/129), by @amovergan and Peter Rukin)
* `cronJobs.<name>.jobLabels` / `jobAnnotations` (and the same keys in `cronJobsGeneral`) render `spec.jobTemplate.metadata`, so Jobs created by a CronJob can carry their own labels and annotations. Per-CronJob keys override `cronJobsGeneral` keys. `jobTemplate.metadata` is omitted when both are empty, so existing manifests do not change ([#131](https://github.com/nixys/nxs-universal-chart/issues/131), [#132](https://github.com/nixys/nxs-universal-chart/pull/132), by @insidieux and Peter Rukin)

### Fixed
* Deployments and StatefulSets no longer render `spec.replicas` when `replicas` is unset. Previously the chart always rendered `replicas: 1`, and every `helm upgrade` reset the replica count managed by a HorizontalPodAutoscaler (or KEDA). Kubernetes still defaults such workloads to 1 replica. Explicit values, including `0`, are preserved ([#130](https://github.com/nixys/nxs-universal-chart/pull/130), by @movergan)

### Changed
* Deployments and StatefulSets targeted by an enabled `hpas.<name>` entry (matched by `scaleTargetRef.name` and `scaleTargetRef.kind`, default `Deployment`) never render `spec.replicas`, even when `replicas` is set, so the HPA keeps ownership of the replica count (by Peter Rukin)

### Upgrade notes
* For HPA-managed workloads, the first upgrade to this version removes `spec.replicas` from the manifest. With Helm's client-side three-way merge this deletes the field, and the API server defaults it to `1`, so the workload briefly scales down to 1 replica until the HPA scales it back up. This happens once (previously it happened on every upgrade). To avoid it, upgrade during low traffic or temporarily raise `hpas.<name>.minReplicas`
* Workloads without an HPA that were scaled manually (for example with `kubectl scale`) and have no `replicas` value are no longer reset to 1 on upgrade. Set `replicas` explicitly if the chart should enforce the count

## [3.2.1] - August 20, 2026
### Fixed
* `defaultImageTag` and container `imageTag` no longer fail schema validation when the value is numeric (e.g. a fully numeric `CI_COMMIT_SHORT_SHA`): both now accept string, number, and boolean values ([#127](https://github.com/nixys/nxs-universal-chart/issues/127))
* numeric image tags are rendered as plain strings instead of the Go float notation (`nginx:20250811` instead of `nginx:2.0250811e+07`)

## [3.0.11] - April 20, 2026
### Fixed
* fixed error: configmaps and Secrets annotated by default hooks cannot be uninstalled

## [3.0.10] - April 20, 2026
### Changed
* `autoRolloutChecksums` now generates checksum annotations only for ConfigMaps, Secrets, and SealedSecrets that are actually referenced by a given workload (via `envConfigmaps`, `envSecrets`, `envsFromConfigmap`, `envsFromSecret`, or typed `volumes`), instead of checksumming every resource in the release. Global `envs`/`secretEnvs` checksums remain on all workloads.

### Added
* added new pre-release subchart `NUC CloudNativePG` to dependency list
* added new pre-release subchart `NUC MySQL Percona Operator` to dependency list
* added new pre-release subchart `NUC ELK` to dependency list
* added new pre-release subchart `NUC RabbitMQ` to dependency list
* added new pre-release subchart `NUC Clickhouse` to dependency list

## [3.0.8] - April 13, 2026
### Added
* added `stdin` and `tty` support for containers and initContainers

## [3.0.7] - April 13, 2026
### Added
* Add new templates for nuc-istio: AuthorizationPolicy, DestinationRule, EnvoyFilter, Gateway, PeerAuthentication, ProxyConfig, RequestAuthentication, ServiceEntry, Sidecar, Telemetry, VirtualService, WasmPlugin, WorkloadEntry, WorkloadGroup.
* Add new templates for nuc-vault-secret-operator: HCPAuth, HCPVaultSecretsApp, SecretTransformation, VaultAuthGlobal, VaultConnection, VaultDynamicSecret, VaultPKISecret.

### Fixed
* Fix error with multi env.
* Add new unit tests for this case.

## [3.0.2] - March 30, 2026

### Breaking Changes
* project migrated to the new `nuc-*` dependency model with OCI-hosted subcharts
* several previously embedded integration templates were removed from the root chart and are now expected to come from dedicated dependency subcharts
* values are now formally validated by `values.schema.json`
* the old list-based top-level values contract is no longer considered valid; object-based resource maps are now the supported format

### Added
* added a formal `values.schema.json` describing the chart values contract
* added `values.yaml.example` covering all main template families
* added a `Makefile` for local dependency management, linting, docs generation, smoke checks, and e2e execution
* added helper scripts:
  * `scripts/helm-deps.sh`
  * `scripts/helm-docs.sh`
* added project documentation:
  * `docs/AGENTS.md`
  * `docs/CONTRIBUTING.md`
  * `docs/DEPENDENCY.md`
  * `docs/TESTS.MD`
  * `docs/README.md.gotmpl`
  * `docs/CODE_OF_CONDUCT.md`
  * `docs/SECURITY.md`
* added a compatibility layer in `templates/_compat.tpl` to override helper behavior until the published `nuc-common` dependency catches up
* added first-class templates for:
  * `Pod`
  * `DaemonSet`
  * `NetworkPolicy`
  * `PersistentVolume`
* added unit, smoke, and end-to-end test suites

### Changed
* templates reorganized from a flat layout into domain-based directories:
  * `templates/workloads/`
  * `templates/batch/`
  * `templates/networking/`
  * `templates/security/`
  * `templates/storage/`
  * `templates/observability/`
  * `templates/rbac/`
  * `templates/misc/`
* root README fully rewritten and now generated via `helm-docs`
* `values.yaml` reworked into a documented, family-based values contract
* added `workloadMode` to limit rendering to selected workload families:
  * `auto`
  * `deployment`
  * `daemonset`
  * `pod`
  * `statefulset`
  * `batch`
  * `job`
  * `cronjob`
  * `hook`
  * `none`
* introduced a centralized GitOps metadata layer:
  * `gitops.commonLabels`
  * `gitops.commonAnnotations`
  * `gitops.argo.*`
  * `gitops.flux.*`
  * resource-level `gitops` overrides
* values/schema model unified around reusable definitions:
  * `baseWorkload`
  * `baseWorkloadGeneral`
  * specialized reusable definitions for workload, batch, and hook families
* top-level values schema moved away from generic `freeFormObject` / `objectMap` / `objectOrYamlMap` references to named resource-family definitions

### Improved
* rendering is now deterministic and GitOps-friendly:
  * `generic.fullnameOverride`
  * `generic.nameSuffix`
  * `generic.deterministicNames`
* improved Argo CD and Flux support with centralized labels and annotations
* containers and initContainers now support both `list` and `map` forms
* improved shared pod-spec helper behavior for:
  * `topologySpreadConstraints`
  * `restartPolicy`
  * `startupProbe`
  * `serviceAccountName`
  * `hostAliases`
  * `tolerations`
  * `affinity`
  * `priorityClassName`
  * `dnsPolicy`
  * `imagePullSecrets`
  * typed volumes and volume mounts
* improved batch resource support with:
  * `CronJob.spec.timeZone`
  * reusable batch/general schema definitions
* improved `StatefulSet` service behavior with automatic governing headless Service generation when no explicit Service is provided

### Fixed
* removed non-deterministic rendering behavior that caused noisy GitOps diffs
* fixed fallback naming for unnamed containers and initContainers
* fixed helper compatibility gaps before the published `nuc-common` update
* added `restartPolicy` support to the shared pod helper
* improved backward compatibility coverage against previous release tags

### Testing
* added unit coverage for:
  * workloads
  * batch resources
  * services and ingress
  * network policy
  * configmaps and secrets
  * PV/PVC
  * HPA/PDB
  * RBAC
* added smoke scenarios for:
  * empty render
  * schema validation
  * rendering contract
  * example render
  * kubeconform validation
* added kind-based e2e installation tests covering readiness of the main rendered resources

### Removed
* removed the old flat template layout from the chart root
* removed legacy sample manifests under `docs/samples/`
* removed several embedded integration templates in favor of dependency-backed `nuc-*` modules

## 2.8.3 - December 26, 2024
* feature: Made `progressDeadlineSeconds` configurable in deployments

## 2.8.2 - December 09, 2024
* feature: Implemented support for SealedSecrets ([#77](https://github.com/nixys/nxs-universal-chart/issues/77))
* feature: Added cronjob suspend parameter
* docs update

## 2.8.1 - August 30, 2024
* feature: Added the ability to set k8s version, helm version, API versions of k8s-resources via values.yaml (global.helmVersion etc.)
* feature: Added the ability to set tolerations at the level of all deployed workloads. It's important to note that tolerations at the level of a specific resource will override global tolerations
* fix: Fixed syntax errors in _app.tpl that caused lines to stick together (helpers.app.selectorLabels, helpers.app.genericSelectorLabels)
* fix: Fixed template for Istio DestinationRule: added conditions to check if subsets and exportTo are set in values.yaml

## 2.8.0 - August 06, 2024
* feature: Implemented native support for Istio resources. ([#71]https://github.com/nixys/nxs-universal-chart/issues/71)
* docs update

## 2.7.0 - June 06, 2024
* feature: Implemented native support for Traefik resources. ([#68]https://github.com/nixys/nxs-universal-chart/issues/68)
* feature: BinaryData configmaps ([#67](https://github.com/nixys/nxs-universal-chart/pull/67))
* fix: jobsGeneral.labels not specified in template ([#69](https://github.com/nixys/nxs-universal-chart/issues/69))
* TODO: Add readme to new resources

## 2.6.0 - March 15, 2024
* feature: Better rendering for ConfigMap resources, added support for b64 encoded strings for easier setting of values via CLI. 
* feature: Support for certmanager custom resources ([#48](https://github.com/nixys/nxs-universal-chart/issues/48))
* feature: Support loadBalancerClass, allocateLoadBalancerNodePorts and externalTrafficPolicy for LoadBalancer type services ([#63](https://github.com/nixys/nxs-universal-chart/issues/63))
* fix: PVC name rendering ([#64](https://github.com/nixys/nxs-universal-chart/issues/64))
* TODO: Add readme to new resources

## 2.5.1 - January 10, 2024
* feature: add priorityClassName as option for every workload
* fix: statefulset typos

## 2.5.0 - November 17, 2023
* feature: add affinity as general option for every resourse
* fix: added missing options to readme
* fix: attaching pvc to existing pv

## 2.4.1 - August 23, 2023
* fix: render serviceaccount names
* fix: merging env if both general and container envs are used ([#50](https://github.com/nixys/nxs-universal-chart/issues/50))
* fix: deploymentsGeneral.annotation applying to deployment ([#49](https://github.com/nixys/nxs-universal-chart/issues/49))


## 2.4.0 - July 21, 2023
* feature: add Service Account workload to create serviceaccount and coresponding roles/clusterroles with bindings
* fix: default container and init-container names
* docs update
* feature: add emptyDir type in `volumes`

## 2.3.0 - Mar 07, 2023

* feature: add typed volumes via generic and workloads generals parameter `volumes` 
* feature: add labels form workload `extraSelectorLabels` parameter to pod affinity preset
* feature: add generic and workloads generals parameter `volumeMounts`
* deprecation: generic and workloads generals parameter `extraVolumeMounts` is marked as deprecated
* fix: increased affinity weight for "soft" rules

## 2.2.1 - Unreleased
* feature: add `Certificate` and `Issuser/ClusterIssuer` rendering ([cert-manager](https://cert-manager.io/docs/reference/api-docs) resources)

## 2.2.0 - Feb 20, 2023

* changed license to Apache2.0
* feature: add StatefilSet workload
* feature: add `startupProbe` to containers
* feature: add generic parameter `usePredefinedAffinity` for enable/disable predefined affinity usage in workloads (`true` by default)
* feature: add workloads parameter `usePredefinedAffinity` for enable/disable predefined affinity usage (not used by default)
* feature: add `env`, `envsFromConfigmap`, `envsFromSecret`, `envFrom`, `envConfigmaps`, `envSecrets` parameters to workloads generals
* deprecation: generic parameter `usePredefinedAffinity` will change default value to `false` in version 3.0
* improvement: pod template moved to helper
* docs update

## 2.1.4 - Aug 29, 2022

* feature: add clusterIP parameter for service

## 2.1.3 - Aug 1, 2022

* fix: rolled back parameter `servicemonitors` and marked as deprecated

## 2.1.2 - Aug 1, 2022

* fix: parameter `servicemonitors` has been renamed to `serviceMonitors`

## 2.1.1 - Jul 18, 2022

* fix: templating for ingress hostnames with empty values

## 2.1.0 - Jul 14, 2022

* fix: quotes to string values in ConfigMap
* fix: for random container name by lowercase
* feature: add templating for ingress hostnames
* feature: add generic parameter `extraImagePullSecrets` for workloads
* feature: add workloads parameter `extraImagePullSecrets`
* deprecation: workloads parameter `imagePullSecrets` is marked as deprecated
* docs update

## 2.0.1 - Jun 9, 2022

* added `defaultImagePullPolicy`
* docs minor fix

## 2.0.0 - May 30, 2022

* feature: add HPA support
* feature: add PDB support
* using `maps` instead of `list` for declare manifests
* docs update
* samples update

## 1.0.6 - May 6, 2022

* fix nindent for `securityContext`

## 1.0.5 - May 5, 2022

* feature: add template for workloads images
* fix `securityContext` for pod and container levels
* set default protocol TCP for service port
* set default service port name
* doc update

## 1.0.4 - April 15, 2022

* fix Service nodePort

## 1.0.3 - April 12, 2022

* fix helm hooks annotations custom annotations

## 1.0.2 - April 5, 2022

* fix helm hooks annotations for PVC

## 1.0.1 - April 4, 2022

* fix servicemonitor's selector rendering
