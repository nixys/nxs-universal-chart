{{/*
Compatibility overrides for the published nuc-common version referenced by this chart.
Remove these once the dependency includes the same fixes.
*/}}

{{- define "helpers.app.name" -}}
{{- $name := default .Release.Name .Values.nameOverride -}}
{{- if and .Values.generic (hasKey .Values.generic "fullnameOverride") .Values.generic.fullnameOverride -}}
{{- $name = include "helpers.tplvalues.render" (dict "value" .Values.generic.fullnameOverride "context" .) -}}
{{- end -}}
{{- if and .Values.generic (hasKey .Values.generic "nameSuffix") .Values.generic.nameSuffix -}}
{{- $name = printf "%s-%s" $name (include "helpers.tplvalues.render" (dict "value" .Values.generic.nameSuffix "context" .)) -}}
{{- end -}}
{{- $name | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "helpers.app.fullname" -}}
{{- if .name -}}
{{- if eq .context.Values.releasePrefix "-" -}}
{{- .name | trunc 63 | trimSuffix "-" -}}
{{- else if .context.Values.releasePrefix -}}
{{- printf "%s-%s" .context.Values.releasePrefix .name | trunc 63 | trimAll "-" -}}
{{- else -}}
{{- printf "%s-%s" (include "helpers.app.name" .context) .name | trunc 63 | trimSuffix "-" -}}
{{- end -}}
{{- else -}}
{{- include "helpers.app.name" .context -}}
{{- end -}}
{{- end -}}

{{- define "helpers.app.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "helpers.app.genericSelectorLabels" -}}
{{- if and $.Values.generic (hasKey $.Values.generic "extraSelectorLabels") -}}
{{- with $.Values.generic.extraSelectorLabels -}}
{{ include "helpers.tplvalues.render" (dict "value" . "context" $) }}
{{- end -}}
{{- end -}}
{{- end -}}

{{- define "helpers.app.defaultSelectorLabels" -}}
app.kubernetes.io/name: {{ include "helpers.app.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end -}}

{{- define "helpers.app.selectorLabels" -}}
{{- $useDefaults := true -}}
{{- if and .Values.generic (hasKey .Values.generic "useDefaultSelectorLabels") -}}
{{- $useDefaults = .Values.generic.useDefaultSelectorLabels -}}
{{- end -}}
{{- $labels := include "helpers.app.genericSelectorLabels" . | fromYaml -}}
{{- if $useDefaults -}}
{{- $labels = merge $labels (include "helpers.app.defaultSelectorLabels" . | fromYaml) -}}
{{- end -}}
{{- with $labels }}{{ toYaml . }}{{ end -}}
{{- end -}}

{{- define "helpers.app.matchLabels" -}}
{{- $labels := include "helpers.app.selectorLabels" .context | fromYaml -}}
{{- with .value }}
{{- $labels = merge (include "helpers.tplvalues.render" (dict "value" . "context" $.context) | fromYaml) $labels -}}
{{- end -}}
{{- if not $labels -}}
{{- fail (printf "%s: selector is empty, set extraSelectorLabels when generic.useDefaultSelectorLabels is false" .resource) -}}
{{- end -}}
{{ toYaml $labels }}
{{- end -}}

{{- define "helpers.app.podSelectorLabels" -}}
{{- $labels := merge (include "helpers.app.genericSelectorLabels" .context | fromYaml) (include "helpers.app.defaultSelectorLabels" .context | fromYaml) -}}
{{- with .value }}
{{- $labels = merge (include "helpers.tplvalues.render" (dict "value" . "context" $.context) | fromYaml) $labels -}}
{{- end -}}
{{ toYaml $labels }}
{{- end -}}

{{- define "helpers.affinities.pods.labelSelector" -}}
{{- $labels := merge (dict) (default dict .extraLabels) (include "helpers.app.selectorLabels" .context | fromYaml) -}}
{{- if not $labels -}}
{{- fail "pod affinity preset: selector is empty, set generic.extraSelectorLabels when generic.useDefaultSelectorLabels is false" -}}
{{- end -}}
labelSelector:
  matchLabels:
    {{- toYaml $labels | nindent 4 }}
namespaces:
  - {{ .context.Release.Namespace | quote }}
topologyKey: kubernetes.io/hostname
{{- end -}}

{{- define "helpers.app.labels" -}}
{{ merge (include "helpers.app.genericSelectorLabels" . | fromYaml) (include "helpers.app.defaultSelectorLabels" . | fromYaml) | toYaml }}
helm.sh/chart: {{ include "helpers.app.chart" . }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
{{- if and .Values.generic (hasKey .Values.generic "labels") -}}
{{- with .Values.generic.labels }}
{{ include "helpers.tplvalues.render" (dict "value" . "context" $) }}
{{- end -}}
{{- end -}}
{{- end -}}

{{- define "helpers.app.genericAnnotations" -}}
{{- if and .Values.generic (hasKey .Values.generic "annotations") -}}
{{- with .Values.generic.annotations }}
{{ include "helpers.tplvalues.render" (dict "value" . "context" $) }}
{{- end -}}
{{- end -}}
{{- end -}}

{{/*
Default hook annotations for generated ConfigMaps and Secrets.

Backward compatibility:
- if generic.hookAnnotations is not defined, keep the historical defaults
- if generic.hookAnnotations is defined as null, disable default hook annotations
*/}}
{{- define "helpers.app.defaultHookAnnotations" -}}
{{- $defaultHookAnnotations := dict "helm.sh/hook" "pre-install,pre-upgrade" "helm.sh/hook-weight" "-999" "helm.sh/hook-delete-policy" "before-hook-creation" -}}
{{- if and .Values.generic (hasKey .Values.generic "hookAnnotations") -}}
  {{- with .Values.generic.hookAnnotations }}
{{ include "helpers.tplvalues.render" (dict "value" . "context" $) }}
  {{- end -}}
{{- else -}}
{{ toYaml $defaultHookAnnotations }}
{{- end -}}
{{- end -}}

{{/*
Backward-compatible alias retained for older charts.
*/}}
{{- define "helpers.app.hooksAnnotations" -}}
{{- $ctx := .context | default . -}}
{{- include "helpers.app.defaultHookAnnotations" $ctx -}}
{{- end -}}

{{/*
Compatibility override for the published nuc-common helper:
- tolerate null workload entries inside object maps
- support hooks/jobs/cronJobs values provided as YAML strings
*/}}
{{- define "helpers.deprecation.workload.imagePullSecrets.family" -}}
{{- $items := .items | default dict -}}
{{- range $name := keys $items | sortAlpha }}
{{- $workload := get $items $name -}}
{{- if kindIs "map" $workload -}}
{{- with (get $workload "imagePullSecrets") }}

** WARNING **

You use deprecated option `imagePullSecrets` for {{ $.kind }} "{{ $name }}". Please use `extraImagePullSecrets` instead.
{{- end }}
{{- end }}
{{- end }}
{{- end -}}

{{- define "helpers.deprecation.workload.imagePullSecrets" -}}
{{- $hooks := dict -}}
{{- $cronJobs := dict -}}
{{- $jobs := dict -}}
{{- if kindIs "string" .Values.hooks -}}
{{- $hooks = fromYaml .Values.hooks | default dict -}}
{{- else if kindIs "map" .Values.hooks -}}
{{- $hooks = .Values.hooks -}}
{{- end -}}
{{- if kindIs "string" .Values.cronJobs -}}
{{- $cronJobs = fromYaml .Values.cronJobs | default dict -}}
{{- else if kindIs "map" .Values.cronJobs -}}
{{- $cronJobs = .Values.cronJobs -}}
{{- end -}}
{{- if kindIs "string" .Values.jobs -}}
{{- $jobs = fromYaml .Values.jobs | default dict -}}
{{- else if kindIs "map" .Values.jobs -}}
{{- $jobs = .Values.jobs -}}
{{- end -}}
{{- include "helpers.deprecation.workload.imagePullSecrets.family" (dict "kind" "deployment" "items" (.Values.deployments | default dict)) -}}
{{- include "helpers.deprecation.workload.imagePullSecrets.family" (dict "kind" "hook" "items" $hooks) -}}
{{- include "helpers.deprecation.workload.imagePullSecrets.family" (dict "kind" "cronjob" "items" $cronJobs) -}}
{{- include "helpers.deprecation.workload.imagePullSecrets.family" (dict "kind" "job" "items" $jobs) -}}
{{- end -}}

{{- define "helpers.app.gitopsLabels" -}}
{{- $ctx := .context -}}
{{- $general := .general | default dict -}}
{{- $value := .value | default dict -}}
{{- $labels := dict -}}
{{- $globalGitops := $ctx.Values.gitops | default dict -}}
{{- $generalGitops := get $general "gitops" | default dict -}}
{{- $valueGitops := get $value "gitops" | default dict -}}
{{- with (get $globalGitops "commonLabels") }}{{- $labels = mergeOverwrite $labels ((fromYaml (include "helpers.tplvalues.render" (dict "value" . "context" $ctx))) | default dict) -}}{{- end -}}
{{- with (get $generalGitops "commonLabels") }}{{- $labels = mergeOverwrite $labels ((fromYaml (include "helpers.tplvalues.render" (dict "value" . "context" $ctx))) | default dict) -}}{{- end -}}
{{- with (get $valueGitops "commonLabels") }}{{- $labels = mergeOverwrite $labels ((fromYaml (include "helpers.tplvalues.render" (dict "value" . "context" $ctx))) | default dict) -}}{{- end -}}
{{- $fluxEnabled := false -}}
{{- $globalFlux := get $globalGitops "flux" | default dict -}}
{{- $generalFlux := get $generalGitops "flux" | default dict -}}
{{- $valueFlux := get $valueGitops "flux" | default dict -}}
{{- if hasKey $globalFlux "enabled" }}{{- $fluxEnabled = $globalFlux.enabled -}}{{- end -}}
{{- if hasKey $generalFlux "enabled" }}{{- $fluxEnabled = $generalFlux.enabled -}}{{- end -}}
{{- if hasKey $valueFlux "enabled" }}{{- $fluxEnabled = $valueFlux.enabled -}}{{- end -}}
{{- if $fluxEnabled -}}
{{- with (get $globalFlux "labels") }}{{- $labels = mergeOverwrite $labels ((fromYaml (include "helpers.tplvalues.render" (dict "value" . "context" $ctx))) | default dict) -}}{{- end -}}
{{- with (get $generalFlux "labels") }}{{- $labels = mergeOverwrite $labels ((fromYaml (include "helpers.tplvalues.render" (dict "value" . "context" $ctx))) | default dict) -}}{{- end -}}
{{- with (get $valueFlux "labels") }}{{- $labels = mergeOverwrite $labels ((fromYaml (include "helpers.tplvalues.render" (dict "value" . "context" $ctx))) | default dict) -}}{{- end -}}
{{- end -}}
{{- if $labels }}{{ toYaml $labels }}{{- end -}}
{{- end -}}

{{- define "helpers.app.gitopsAnnotations" -}}
{{- $ctx := .context -}}
{{- $general := .general | default dict -}}
{{- $value := .value | default dict -}}
{{- $annotations := dict -}}
{{- $globalGitops := $ctx.Values.gitops | default dict -}}
{{- $generalGitops := get $general "gitops" | default dict -}}
{{- $valueGitops := get $value "gitops" | default dict -}}
{{- with (get $globalGitops "commonAnnotations") }}{{- $annotations = mergeOverwrite $annotations ((fromYaml (include "helpers.tplvalues.render" (dict "value" . "context" $ctx))) | default dict) -}}{{- end -}}
{{- with (get $generalGitops "commonAnnotations") }}{{- $annotations = mergeOverwrite $annotations ((fromYaml (include "helpers.tplvalues.render" (dict "value" . "context" $ctx))) | default dict) -}}{{- end -}}
{{- with (get $valueGitops "commonAnnotations") }}{{- $annotations = mergeOverwrite $annotations ((fromYaml (include "helpers.tplvalues.render" (dict "value" . "context" $ctx))) | default dict) -}}{{- end -}}
{{- $argoEnabled := false -}}
{{- $syncWave := "" -}}
{{- $syncOptions := list -}}
{{- $compareOptions := list -}}
{{- $globalArgo := get $globalGitops "argo" | default dict -}}
{{- $generalArgo := get $generalGitops "argo" | default dict -}}
{{- $valueArgo := get $valueGitops "argo" | default dict -}}
{{- if hasKey $globalArgo "enabled" }}{{- $argoEnabled = $globalArgo.enabled -}}{{- end -}}
{{- if hasKey $generalArgo "enabled" }}{{- $argoEnabled = $generalArgo.enabled -}}{{- end -}}
{{- if hasKey $valueArgo "enabled" }}{{- $argoEnabled = $valueArgo.enabled -}}{{- end -}}
{{- if hasKey $globalArgo "syncWave" }}{{- $syncWave = get $globalArgo "syncWave" -}}{{- end -}}
{{- if hasKey $generalArgo "syncWave" }}{{- $syncWave = get $generalArgo "syncWave" -}}{{- end -}}
{{- if hasKey $valueArgo "syncWave" }}{{- $syncWave = get $valueArgo "syncWave" -}}{{- end -}}
{{- if hasKey $globalArgo "syncOptions" }}{{- $syncOptions = get $globalArgo "syncOptions" | default list -}}{{- end -}}
{{- if hasKey $generalArgo "syncOptions" }}{{- $syncOptions = get $generalArgo "syncOptions" | default list -}}{{- end -}}
{{- if hasKey $valueArgo "syncOptions" }}{{- $syncOptions = get $valueArgo "syncOptions" | default list -}}{{- end -}}
{{- if hasKey $globalArgo "compareOptions" }}{{- $compareOptions = get $globalArgo "compareOptions" | default list -}}{{- end -}}
{{- if hasKey $generalArgo "compareOptions" }}{{- $compareOptions = get $generalArgo "compareOptions" | default list -}}{{- end -}}
{{- if hasKey $valueArgo "compareOptions" }}{{- $compareOptions = get $valueArgo "compareOptions" | default list -}}{{- end -}}
{{- if $argoEnabled -}}
{{- with $syncWave }}{{- $_ := set $annotations "argocd.argoproj.io/sync-wave" (include "helpers.tplvalues.render" (dict "value" . "context" $ctx)) -}}{{- end -}}
{{- if $syncOptions }}
{{- $renderedSyncOptions := fromYamlArray (include "helpers.tplvalues.render" (dict "value" $syncOptions "context" $ctx)) | default list -}}
{{- $_ := set $annotations "argocd.argoproj.io/sync-options" (join "," $renderedSyncOptions) -}}
{{- end -}}
{{- if $compareOptions }}
{{- $renderedCompareOptions := fromYamlArray (include "helpers.tplvalues.render" (dict "value" $compareOptions "context" $ctx)) | default list -}}
{{- $_ := set $annotations "argocd.argoproj.io/compare-options" (join "," $renderedCompareOptions) -}}
{{- end -}}
{{- end -}}
{{- $fluxEnabled := false -}}
{{- $globalFlux := get $globalGitops "flux" | default dict -}}
{{- $generalFlux := get $generalGitops "flux" | default dict -}}
{{- $valueFlux := get $valueGitops "flux" | default dict -}}
{{- if hasKey $globalFlux "enabled" }}{{- $fluxEnabled = $globalFlux.enabled -}}{{- end -}}
{{- if hasKey $generalFlux "enabled" }}{{- $fluxEnabled = $generalFlux.enabled -}}{{- end -}}
{{- if hasKey $valueFlux "enabled" }}{{- $fluxEnabled = $valueFlux.enabled -}}{{- end -}}
{{- if $fluxEnabled -}}
{{- with (get $globalFlux "annotations") }}{{- $annotations = mergeOverwrite $annotations ((fromYaml (include "helpers.tplvalues.render" (dict "value" . "context" $ctx))) | default dict) -}}{{- end -}}
{{- with (get $generalFlux "annotations") }}{{- $annotations = mergeOverwrite $annotations ((fromYaml (include "helpers.tplvalues.render" (dict "value" . "context" $ctx))) | default dict) -}}{{- end -}}
{{- with (get $valueFlux "annotations") }}{{- $annotations = mergeOverwrite $annotations ((fromYaml (include "helpers.tplvalues.render" (dict "value" . "context" $ctx))) | default dict) -}}{{- end -}}
{{- end -}}
{{- if $annotations }}{{ toYaml $annotations }}{{- end -}}
{{- end -}}

{{/*
Merge resource metadata annotations without duplicate keys.

Order of precedence (later wins):
- default hook annotations when includeHooks=true
- fixedAnnotations
- generic annotations
- gitops annotations
- general.annotations
- value.annotations
- extraAnnotations
*/}}
{{- define "helpers.app.annotations" -}}
{{- $ctx := .context -}}
{{- $general := .general | default dict -}}
{{- $value := .value | default dict -}}
{{- $annotations := dict -}}
{{- if .includeHooks -}}
  {{- with (include "helpers.app.defaultHookAnnotations" $ctx | fromYaml) -}}
    {{- $annotations = mergeOverwrite $annotations . -}}
  {{- end -}}
{{- end -}}
{{- with .fixedAnnotations -}}
  {{- if kindIs "string" . -}}
    {{- $annotations = mergeOverwrite $annotations ((fromYaml .) | default dict) -}}
  {{- else -}}
    {{- $annotations = mergeOverwrite $annotations ((fromYaml (include "helpers.tplvalues.render" (dict "value" . "context" $ctx))) | default dict) -}}
  {{- end -}}
{{- end -}}
{{- with (include "helpers.app.genericAnnotations" $ctx | fromYaml) -}}
  {{- $annotations = mergeOverwrite $annotations . -}}
{{- end -}}
{{- with (include "helpers.app.gitopsAnnotations" (dict "context" $ctx "general" $general "value" $value) | fromYaml) -}}
  {{- $annotations = mergeOverwrite $annotations . -}}
{{- end -}}
{{- with (get $general "annotations") -}}
  {{- $annotations = mergeOverwrite $annotations ((fromYaml (include "helpers.tplvalues.render" (dict "value" . "context" $ctx))) | default dict) -}}
{{- end -}}
{{- with (get $value "annotations") -}}
  {{- $annotations = mergeOverwrite $annotations ((fromYaml (include "helpers.tplvalues.render" (dict "value" . "context" $ctx))) | default dict) -}}
{{- end -}}
{{- with .extraAnnotations -}}
  {{- if kindIs "string" . -}}
    {{- $annotations = mergeOverwrite $annotations ((fromYaml .) | default dict) -}}
  {{- else -}}
    {{- $annotations = mergeOverwrite $annotations ((fromYaml (include "helpers.tplvalues.render" (dict "value" . "context" $ctx))) | default dict) -}}
  {{- end -}}
{{- end -}}
{{- if $annotations }}{{ toYaml $annotations }}{{- end -}}
{{- end -}}

{{/*
Merge pod-level annotations without duplicate keys.

Order of precedence (later wins):
- automatic checksum annotations
- generic pod annotations
- general.podAnnotations
- value.podAnnotations
- extraAnnotations
*/}}
{{- define "helpers.workloads.podAnnotations" -}}
{{- $ctx := .context -}}
{{- $general := .general | default dict -}}
{{- $value := .value | default dict -}}
{{- $annotations := dict -}}
{{- with (include "helpers.workloads.autoChecksumAnnotations" (dict "context" $ctx "general" $general "value" $value) | fromYaml) -}}
  {{- $annotations = mergeOverwrite $annotations . -}}
{{- end -}}
{{- if and $ctx.Values.generic (hasKey $ctx.Values.generic "podAnnotations") -}}
  {{- with $ctx.Values.generic.podAnnotations -}}
    {{- $annotations = mergeOverwrite $annotations ((fromYaml (include "helpers.tplvalues.render" (dict "value" . "context" $ctx))) | default dict) -}}
  {{- end -}}
{{- end -}}
{{- with (get $general "podAnnotations") -}}
  {{- $annotations = mergeOverwrite $annotations ((fromYaml (include "helpers.tplvalues.render" (dict "value" . "context" $ctx))) | default dict) -}}
{{- end -}}
{{- with (get $value "podAnnotations") -}}
  {{- $annotations = mergeOverwrite $annotations ((fromYaml (include "helpers.tplvalues.render" (dict "value" . "context" $ctx))) | default dict) -}}
{{- end -}}
{{- with .extraAnnotations -}}
  {{- if kindIs "string" . -}}
    {{- $annotations = mergeOverwrite $annotations ((fromYaml .) | default dict) -}}
  {{- else -}}
    {{- $annotations = mergeOverwrite $annotations ((fromYaml (include "helpers.tplvalues.render" (dict "value" . "context" $ctx))) | default dict) -}}
  {{- end -}}
{{- end -}}
{{- if $annotations }}{{ toYaml $annotations }}{{- end -}}
{{- end -}}

{{- define "helpers.workloads.gitOpsSafeMode" -}}
{{ include "helpers.workloads.deterministicNames" . }}
{{- end -}}

{{- define "helpers.workloads.deterministicNames" -}}
{{- $ctx := .context -}}
{{- $deterministicNames := true -}}
{{- if and $ctx.Values.generic (hasKey $ctx.Values.generic "deterministicNames") -}}
{{- $deterministicNames = $ctx.Values.generic.deterministicNames -}}
{{- else if and $ctx.Values.gitOps (hasKey $ctx.Values.gitOps "safeMode") -}}
{{- $deterministicNames = $ctx.Values.gitOps.safeMode -}}
{{- end -}}
{{- if $deterministicNames -}}true{{- else -}}false{{- end -}}
{{- end -}}

{{- define "helpers.workloads.modeEnabled" -}}
{{- $mode := default "auto" .context.Values.workloadMode | lower -}}
{{- $kind := .kind | lower -}}
{{- if eq $mode "auto" -}}
true
{{- else if eq $mode "none" -}}
false
{{- else if and (eq $mode "deployment") (eq $kind "deployment") -}}
true
{{- else if and (eq $mode "daemonset") (eq $kind "daemonset") -}}
true
{{- else if and (eq $mode "pod") (eq $kind "pod") -}}
true
{{- else if and (eq $mode "statefulset") (eq $kind "statefulset") -}}
true
{{- else if and (or (eq $mode "batch") (eq $mode "jobs") (eq $mode "jobs-only") (eq $mode "jobsonly")) (or (eq $kind "job") (eq $kind "cronjob") (eq $kind "hook")) -}}
true
{{- else if and (eq $mode "job") (eq $kind "job") -}}
true
{{- else if and (eq $mode "cronjob") (eq $kind "cronjob") -}}
true
{{- else if and (eq $mode "hook") (eq $kind "hook") -}}
true
{{- else -}}
false
{{- end -}}
{{- end -}}

{{- define "helpers.workloads.containerEntries" -}}
{{- $entries := list -}}
{{- if kindIs "map" .value -}}
  {{- range $entryName := keys .value | sortAlpha -}}
    {{- $entry := (fromYaml (toYaml (get $.value $entryName | default dict))) | default dict -}}
    {{- if not (hasKey $entry "name") }}{{- $_ := set $entry "name" $entryName -}}{{- end -}}
    {{- $entries = append $entries $entry -}}
  {{- end -}}
{{- else if kindIs "slice" .value -}}
  {{- range .value -}}
    {{- $entries = append $entries ((fromYaml (toYaml (. | default dict))) | default dict) -}}
  {{- end -}}
{{- end -}}
{{ toYaml $entries }}
{{- end -}}

{{- define "helpers.conditions.isDisabled" -}}
{{- $entry := .entry | default "entry" -}}
{{- if not (hasKey .item "disabled") -}}
  false
{{- else -}}
  {{- $val := get .item "disabled" -}}
  {{- if kindIs "bool" $val -}}
    {{- if $val }}true{{ else }}false{{ end -}}
  {{- else if kindIs "string" $val -}}
    {{- $rendered := tpl $val .context | trim -}}
    {{- if or (eq $rendered "true") (eq $rendered "false") -}}
      {{- $rendered -}}
    {{- else -}}
      {{- fail (printf "%s: disabled must evaluate to lowercase \"true\" or \"false\", got %q" $entry $rendered) -}}
    {{- end -}}
  {{- else -}}
    {{- fail (printf "%s: disabled must be a boolean or string, got %s" $entry (kindOf $val)) -}}
  {{- end -}}
{{- end -}}
{{- end -}}

{{- define "helpers.workloads.envs" -}}
{{- $ctx := .context -}}
{{- $general := .general | default dict -}}
{{- $v := .value | default dict -}}
{{- $envs := list $general.env $v.env -}}
{{- if and (kindIs "map" $general.env) (kindIs "map" $v.env) -}}
{{- $family := dict -}}
{{- $containerOnly := dict -}}
{{- range $key, $value := $general.env }}{{ $_ := set $family $key $value }}{{ end -}}
{{- range $key, $value := $v.env -}}
{{- if hasKey $family $key }}{{ $_ := set $family $key $value }}{{ else }}{{ $_ := set $containerOnly $key $value }}{{ end -}}
{{- end -}}
{{- $envs = list $family $containerOnly -}}
{{- end -}}
{{- $hasEnv := false -}}
{{- range $envs -}}
{{- if kindIs "map" . -}}
{{- range $_, $value := . -}}
{{- if ne $value nil -}}{{- $hasEnv = true -}}{{- end -}}
{{- end -}}
{{- else if . -}}
{{- $hasEnv = true -}}
{{- end -}}
{{- end -}}
{{- if or $general.envsFromConfigmap $v.envsFromConfigmap $general.envsFromSecret $v.envsFromSecret $hasEnv -}}
env:
{{- with $general.envsFromConfigmap }}
{{ include "helpers.configmaps.includeEnv" (dict "value" . "context" $ctx) | nindent 2 }}
{{- end }}
{{- with $v.envsFromConfigmap }}
{{ include "helpers.configmaps.includeEnv" (dict "value" . "context" $ctx) | nindent 2 }}
{{- end }}
{{- with $general.envsFromSecret }}
{{ include "helpers.secrets.includeEnv" (dict "value" . "context" $ctx) | nindent 2 }}
{{- end }}
{{- with $v.envsFromSecret }}
{{ include "helpers.secrets.includeEnv" (dict "value" . "context" $ctx) | nindent 2 }}
{{- end }}
{{- $seen := dict }}
{{- range $envs }}
{{- if kindIs "map" . }}
{{- range $key, $value := . }}
{{- if ne $value nil }}
{{- $name := $key }}
{{- if contains "{{" $key }}
{{- $name = include "helpers.tplvalues.render" (dict "value" $key "context" $ctx) }}
{{- end }}
{{- if not $name }}
{{- fail (printf "env: variable name %q renders to an empty string" $key) }}
{{- end }}
{{- if hasKey $seen $name }}
{{- fail (printf "env: variable names %q and %q both render to %q" (get $seen $name) $key $name) }}
{{- end }}
{{- $_ := set $seen $name $key }}
  - name: {{ $name | quote }}
{{- if kindIs "map" $value }}
{{- if not $value.valueFrom }}
{{- fail (printf "env: variable %q must be a string, null, or an object with valueFrom" $key) }}
{{- end }}
    valueFrom: {{- include "helpers.tplvalues.render" (dict "value" $value.valueFrom "context" $ctx) | nindent 6 }}
{{- else }}
    value: {{ include "helpers.tplvalues.render" (dict "value" $value "context" $ctx) | quote }}
{{- end }}
{{- end }}
{{- end }}
{{- else if . }}
{{ include "helpers.tplvalues.render" (dict "value" . "context" $ctx) | nindent 2 }}
{{- end }}
{{- end }}
{{- end -}}
{{- end -}}

{{- define "helpers.workloads.environment" -}}
{{- $ctx := .context -}}
{{- $family := .general | default dict -}}
{{- $container := .value -}}
{{- $shared := $ctx.Values.sharedEnvironment | default dict -}}
{{- $local := dict "context" $ctx "value" $container -}}
{{- if not .init -}}
  {{- $_ := set $local "general" $family -}}
{{- end -}}
{{- $env := include "helpers.workloads.envs" $local -}}
{{- $envFrom := include "helpers.workloads.envsFrom" $local | trim -}}
{{- $result := dict "env" $env "envFrom" $envFrom "configMaps" (dict) "secrets" (dict) -}}
{{- $sharedEnv := list -}}
{{- if or $shared.env $shared.envsFromConfigmap $shared.envsFromSecret -}}
  {{- $shadowed := dict -}}
  {{- range (fromYaml $env).env -}}
    {{- if and (kindIs "map" .) (hasKey . "name") -}}
      {{- $_ := set $shadowed (.name | toString) true -}}
    {{- end -}}
  {{- end -}}
  {{- $candidates := list -}}
  {{- range $source := list
      (dict "values" $shared.envsFromConfigmap "helper" "helpers.configmaps.includeEnv" "kind" "configMaps")
      (dict "values" $shared.envsFromSecret "helper" "helpers.secrets.includeEnv" "kind" "secrets") -}}
    {{- range $resource, $keys := $source.values -}}
      {{- range (include $source.helper (dict "value" (dict $resource $keys) "context" $ctx) | fromYamlArray) -}}
        {{- $candidates = append $candidates (dict "entry" . "kind" $source.kind "resource" $resource) -}}
      {{- end -}}
    {{- end -}}
  {{- end -}}
  {{- $defaults := $shared.env -}}
  {{- if kindIs "map" $defaults -}}
    {{- $defaults = deepCopy $defaults -}}
    {{- range $scope := list ($local.general | default dict) $container -}}
      {{- if kindIs "map" $scope.env -}}
        {{- range $key, $_ := $scope.env -}}
          {{- $_ := unset $defaults $key -}}
        {{- end -}}
      {{- end -}}
    {{- end -}}
  {{- end -}}
  {{- range (include "helpers.workloads.envs" (dict "value" (dict "env" $defaults) "context" $ctx) | fromYaml).env -}}
    {{- $candidates = append $candidates (dict "entry" .) -}}
  {{- end -}}
  {{- $seen := dict -}}
  {{- range $candidate := $candidates -}}
    {{- $name := "" -}}
    {{- if and (kindIs "map" $candidate.entry) (hasKey $candidate.entry "name") -}}
      {{- $name = $candidate.entry.name | toString -}}
    {{- end -}}
    {{- if not (hasKey $shadowed $name) -}}
      {{- if and $name (hasKey $seen $name) -}}
        {{- fail (printf "sharedEnvironment: duplicate variable name %q" $name) -}}
      {{- end -}}
      {{- $_ := set $seen $name true -}}
      {{- $sharedEnv = append $sharedEnv $candidate.entry -}}
      {{- if $candidate.kind -}}
        {{- $_ := set (get $result $candidate.kind) $candidate.resource true -}}
      {{- end -}}
    {{- end -}}
  {{- end -}}
{{- end -}}
{{- if $sharedEnv -}}
  {{- $_ := set $result "env" (printf "env:%s%s" (toYaml $sharedEnv | nindent 2) (trimPrefix "env:" $env)) -}}
{{- end -}}
{{- $sharedFrom := dict -}}
{{- range $field := list "envConfigmaps" "envSecrets" "envFrom" -}}
  {{- $familyList := get $family $field -}}
  {{- if and (get $shared $field) (or (not (hasKey $family $field)) (and $.init $familyList)) -}}
    {{- $_ := set $sharedFrom $field (get $shared $field) -}}
  {{- end -}}
{{- end -}}
{{- range $field, $kind := dict "envConfigmaps" "configMaps" "envSecrets" "secrets" -}}
  {{- range (get $sharedFrom $field | default list) -}}
    {{- if and (kindIs "string" .) . -}}
      {{- $name := include "helpers.tplvalues.render" (dict "value" . "context" $ctx) -}}
      {{- if $name -}}
        {{- $_ := set (get $result $kind) $name true -}}
      {{- end -}}
    {{- end -}}
  {{- end -}}
{{- end -}}
{{- $imports := include "helpers.workloads.envsFrom" (dict "value" $sharedFrom "context" $ctx) -}}
{{- if $imports -}}
  {{- $_ := set $result "envFrom" (printf "%s%s" (trim $imports) (trimPrefix "envFrom:" $envFrom)) -}}
{{- end -}}
{{- toYaml $result -}}
{{- end -}}

{{- define "helpers.workloads.renderEnvironment" -}}
{{- $field := ternary "initContainers" "containers" (default false .init) -}}
{{- if and .context.Values.sharedEnvironment (has $field (.general.inheritSharedEnvironment | default list)) -}}
{{- $environment := include "helpers.workloads.environment" . | fromYaml -}}
{{ $environment.env | nindent 2 }}
{{ $environment.envFrom | nindent 2 }}
{{- else -}}
{{- $local := dict "context" .context "value" .value -}}
{{- if not .init -}}
  {{- $_ := set $local "general" (.general | default dict) -}}
{{- end -}}
{{ include "helpers.workloads.envs" $local | nindent 2 }}
{{ include "helpers.workloads.envsFrom" $local | nindent 2 }}
{{- end -}}
{{- end -}}

{{/*
Coerce a value to its string representation.
Numeric values coming from YAML are float64 in templates, so plain rendering
would turn tags like `20250811` into `2.0250811e+07`.
*/}}
{{- define "helpers.tostring" -}}
{{- $value := .value -}}
{{- if kindIs "float64" $value -}}
  {{- if eq $value (floor $value) -}}
{{- printf "%.0f" $value -}}
  {{- else -}}
{{- printf "%v" $value -}}
  {{- end -}}
{{- else -}}
{{- printf "%v" $value -}}
{{- end -}}
{{- end -}}

{{/*
Resolve container image reference: `<image>:<tag>` with both parts coerced to string.
*/}}
{{- define "helpers.workloads.containerImage" -}}
{{- $context := .context -}}
{{- $container := .container | default dict -}}
{{- $image := $context.Values.defaultImage -}}
{{- with (get $container "image") }}{{- $image = include "helpers.tplvalues.render" (dict "value" . "context" $context) -}}{{- end -}}
{{- $imageTag := $context.Values.defaultImageTag -}}
{{- with (get $container "imageTag") }}{{- $imageTag = include "helpers.tplvalues.render" (dict "value" . "context" $context) -}}{{- end -}}
{{- printf "%s:%s" (include "helpers.tostring" (dict "value" $image)) (include "helpers.tostring" (dict "value" $imageTag)) -}}
{{- end -}}

{{- define "helpers.workloads.containerPolicies" -}}
{{- range $field := list "restartPolicy" "terminationMessagePath" "terminationMessagePolicy" }}
  {{- with (get $.container $field) }}
    {{- with (include "helpers.tplvalues.render" (dict "value" . "context" $.context)) }}
{{ $field }}: {{ . | quote }}
    {{- end }}
  {{- end }}
{{- end }}
{{- end -}}

{{- define "helpers.resources.isEnabled" -}}
{{- $value := .value | default dict -}}
{{- if and $value (not ($value.disabled | default false)) -}}true{{- else -}}false{{- end -}}
{{- end -}}

{{/*
Returns "true" when an enabled entry in .Values.hpas targets the given workload
(scaleTargetRef.kind defaults to Deployment, matching templates/observability/hpa.yaml).
*/}}
{{- define "helpers.workloads.hpaManaged" -}}
{{- $managed := false -}}
{{- range $hpa := (.context.Values.hpas | default dict) -}}
{{- if eq "true" (include "helpers.resources.isEnabled" (dict "value" $hpa)) -}}
{{- with $hpa.scaleTargetRef -}}
{{- if and (eq (toString .name) (toString $.name)) (eq (.kind | default "Deployment") $.kind) -}}
{{- $managed = true -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- end -}}
{{- $managed -}}
{{- end -}}

{{- define "helpers.statefulsets.governingServiceName" -}}
{{- $serviceName := .statefulSet.serviceName | default .name -}}
{{- include "helpers.app.fullname" (dict "name" $serviceName "context" .context) -}}
{{- end -}}

{{- define "helpers.statefulsets.governingServicePorts" -}}
{{- $ports := list -}}
{{- $containers := fromYamlArray (include "helpers.workloads.containerEntries" (dict "value" .statefulSet.containers)) | default list -}}
{{- range $container := $containers }}
  {{- range $port := (get $container "ports" | default list) }}
    {{- $servicePort := dict -}}
    {{- if hasKey $port "name" }}
      {{- $_ := set $servicePort "name" (get $port "name") -}}
    {{- else }}
      {{- $_ := set $servicePort "name" (printf "port-%v" (get $port "containerPort")) -}}
    {{- end }}
    {{- $_ := set $servicePort "port" (get $port "containerPort") -}}
    {{- $_ := set $servicePort "targetPort" ((get $port "name") | default (get $port "containerPort")) -}}
    {{- $_ := set $servicePort "protocol" ((get $port "protocol") | default "TCP") -}}
    {{- $ports = append $ports $servicePort -}}
  {{- end }}
{{- end }}
{{- if not $ports -}}
  {{- fail (printf "StatefulSet %q requires at least one container port to render the governing Service automatically" .name) -}}
{{- end -}}
{{ toYaml $ports }}
{{- end -}}

{{- define "helpers.workloads.referencedResources" -}}
{{- $ctx := .context -}}
{{- $general := .general | default dict -}}
{{- $value := .value | default dict -}}
{{- $referencedConfigMaps := dict -}}
{{- $referencedSecrets := dict -}}
{{- $shared := $ctx.Values.sharedEnvironment | default dict -}}
{{- if or $shared.envsFromConfigmap $shared.envsFromSecret $shared.envConfigmaps $shared.envSecrets -}}
  {{- range $field := $general.inheritSharedEnvironment -}}
    {{- range (include "helpers.workloads.containerEntries" (dict "value" (get $value $field)) | fromYamlArray) -}}
      {{- $environment := include "helpers.workloads.environment" (dict "context" $ctx "general" $general "value" . "init" (eq $field "initContainers")) | fromYaml -}}
      {{- $_ := merge $referencedConfigMaps $environment.configMaps -}}
      {{- $_ := merge $referencedSecrets $environment.secrets -}}
    {{- end -}}
  {{- end -}}
{{- end -}}
{{- /* Collect references from family-level defaults applied to every main container */ -}}
{{- range $configMapName := (get $general "envConfigmaps" | default list) -}}
  {{- if and (kindIs "string" $configMapName) $configMapName -}}
    {{- $_ := set $referencedConfigMaps $configMapName true -}}
  {{- end -}}
{{- end -}}
{{- range $secretName := (get $general "envSecrets" | default list) -}}
  {{- if and (kindIs "string" $secretName) $secretName -}}
    {{- $_ := set $referencedSecrets $secretName true -}}
  {{- end -}}
{{- end -}}
{{- $generalEnvsFromConfigmap := get $general "envsFromConfigmap" | default dict -}}
{{- if kindIs "map" $generalEnvsFromConfigmap -}}
  {{- range $configMapName := keys $generalEnvsFromConfigmap -}}
    {{- if $configMapName -}}
      {{- $_ := set $referencedConfigMaps $configMapName true -}}
    {{- end -}}
  {{- end -}}
{{- end -}}
{{- $generalEnvsFromSecret := get $general "envsFromSecret" | default dict -}}
{{- if kindIs "map" $generalEnvsFromSecret -}}
  {{- range $secretName := keys $generalEnvsFromSecret -}}
    {{- if $secretName -}}
      {{- $_ := set $referencedSecrets $secretName true -}}
    {{- end -}}
  {{- end -}}
{{- end -}}
{{- /* Collect referenced names from all containers and initContainers */ -}}
{{- $containers := list -}}
{{- $containers = concat $containers (fromYamlArray (include "helpers.workloads.containerEntries" (dict "value" $value.containers)) | default list) -}}
{{- $containers = concat $containers (fromYamlArray (include "helpers.workloads.containerEntries" (dict "value" $value.initContainers)) | default list) -}}
{{- range $container := $containers -}}
  {{- /* envConfigmaps: list of configmap names */ -}}
  {{- range (get $container "envConfigmaps" | default list) -}}
    {{- if and (kindIs "string" .) . -}}
      {{- $_ := set $referencedConfigMaps . true -}}
    {{- end -}}
  {{- end -}}
  {{- /* envSecrets: list of secret names */ -}}
  {{- range (get $container "envSecrets" | default list) -}}
    {{- if and (kindIs "string" .) . -}}
      {{- $_ := set $referencedSecrets . true -}}
    {{- end -}}
  {{- end -}}
  {{- /* envsFromConfigmap: map keyed by configmap name */ -}}
  {{- $containerEnvsFromConfigmap := get $container "envsFromConfigmap" | default dict -}}
  {{- if kindIs "map" $containerEnvsFromConfigmap -}}
  {{- range $configMapName := keys $containerEnvsFromConfigmap -}}
    {{- if $configMapName -}}
      {{- $_ := set $referencedConfigMaps $configMapName true -}}
    {{- end -}}
  {{- end -}}
  {{- end -}}
  {{- /* envsFromSecret: map keyed by secret name */ -}}
  {{- $containerEnvsFromSecret := get $container "envsFromSecret" | default dict -}}
  {{- if kindIs "map" $containerEnvsFromSecret -}}
  {{- range $secretName := keys $containerEnvsFromSecret -}}
    {{- if $secretName -}}
      {{- $_ := set $referencedSecrets $secretName true -}}
    {{- end -}}
  {{- end -}}
  {{- end -}}
{{- end -}}
{{- /* Collect referenced names from retained workload, general and generic typed volumes */ -}}
{{- $resolvedVolumes := include "helpers.volumes.resolve" (dict "value" $value "general" $general "context" $ctx) | fromJson -}}
{{- $volumes := $resolvedVolumes.typedList | default list -}}
{{- range $volume := $resolvedVolumes.entries -}}
  {{- if eq $volume.field "volumes" -}}
    {{- $volumes = append $volumes $volume.entry -}}
  {{- end -}}
{{- end -}}
{{- range $vol := $volumes -}}
  {{- if kindIs "map" $vol -}}
    {{- $volType := get $vol "type" | default "" -}}
    {{- $volName := get $vol "name" | default "" -}}
    {{- if and (eq $volType "configMap") $volName -}}
      {{- $_ := set $referencedConfigMaps $volName true -}}
    {{- end -}}
    {{- if and (eq $volType "secret") $volName -}}
      {{- $_ := set $referencedSecrets $volName true -}}
    {{- end -}}
  {{- end -}}
{{- end -}}
configMaps: {{ toJson $referencedConfigMaps }}
secrets: {{ toJson $referencedSecrets }}
{{- end -}}

{{- define "helpers.workloads.autoChecksumAnnotations" -}}
{{- $ctx := .context -}}
{{- $general := .general | default dict -}}
{{- $value := .value | default dict -}}
{{- $annotations := dict -}}
{{- $reserved := dict -}}
{{- $enabled := true -}}
{{- if and $ctx.Values.generic (hasKey $ctx.Values.generic "autoRolloutChecksums") -}}
  {{- $enabled = $ctx.Values.generic.autoRolloutChecksums -}}
{{- end -}}
{{- with $ctx.Values.generic.podAnnotations -}}
  {{- $rendered := fromYaml (include "helpers.tplvalues.render" (dict "value" . "context" $ctx)) | default dict -}}
  {{- range $annotationName := keys $rendered -}}
    {{- $_ := set $reserved $annotationName true -}}
  {{- end -}}
{{- end -}}
{{- with $general.podAnnotations -}}
  {{- $rendered := fromYaml (include "helpers.tplvalues.render" (dict "value" . "context" $ctx)) | default dict -}}
  {{- range $annotationName := keys $rendered -}}
    {{- $_ := set $reserved $annotationName true -}}
  {{- end -}}
{{- end -}}
{{- with $value.podAnnotations -}}
  {{- $rendered := fromYaml (include "helpers.tplvalues.render" (dict "value" . "context" $ctx)) | default dict -}}
  {{- range $annotationName := keys $rendered -}}
    {{- $_ := set $reserved $annotationName true -}}
  {{- end -}}
{{- end -}}
{{- if $enabled -}}
  {{- /* Resolve referenced resources for this workload */ -}}
  {{- $referencedResources := fromYaml (include "helpers.workloads.referencedResources" (dict "context" $ctx "general" $general "value" $value)) | default dict -}}
  {{- if or (not (empty $ctx.Values.envs)) (not (empty $ctx.Values.envsString)) -}}
    {{- if not (hasKey $reserved "checksum/envs") -}}
      {{- $_ := set $annotations "checksum/envs" (sha256sum (printf "%s\n%s" ($ctx.Values.envs | toYaml) (include "helpers.tplvalues.render" (dict "value" $ctx.Values.envsString "context" $ctx)))) -}}
    {{- end -}}
  {{- end -}}
  {{- if or (not (empty $ctx.Values.secretEnvs)) (not (empty $ctx.Values.secretEnvsString)) -}}
    {{- if not (hasKey $reserved "checksum/secret-envs") -}}
      {{- $_ := set $annotations "checksum/secret-envs" (sha256sum (printf "%s\n%s" ($ctx.Values.secretEnvs | toYaml) (include "helpers.tplvalues.render" (dict "value" $ctx.Values.secretEnvsString "context" $ctx)))) -}}
    {{- end -}}
  {{- end -}}
  {{- range $name := keys ($ctx.Values.configMaps | default dict) | sortAlpha }}
    {{- if hasKey (get $referencedResources "configMaps" | default dict) $name -}}
      {{- $configMap := get $ctx.Values.configMaps $name -}}
      {{- if eq "true" (include "helpers.resources.isEnabled" (dict "value" $configMap)) -}}
        {{- $annotationName := printf "checksum/configmap-%s" $name -}}
        {{- if not (hasKey $reserved $annotationName) -}}
          {{- $_ := set $annotations $annotationName (sha256sum (($configMap | toYaml) | trim)) -}}
        {{- end -}}
      {{- end -}}
    {{- end -}}
  {{- end -}}
  {{- range $name := keys ($ctx.Values.secrets | default dict) | sortAlpha }}
    {{- if hasKey (get $referencedResources "secrets" | default dict) $name -}}
      {{- $secret := get $ctx.Values.secrets $name -}}
      {{- if eq "true" (include "helpers.resources.isEnabled" (dict "value" $secret)) -}}
        {{- $annotationName := printf "checksum/secret-%s" $name -}}
        {{- if not (hasKey $reserved $annotationName) -}}
          {{- $_ := set $annotations $annotationName (sha256sum (($secret | toYaml) | trim)) -}}
        {{- end -}}
      {{- end -}}
    {{- end -}}
  {{- end -}}
  {{- range $name := keys ($ctx.Values.sealedSecrets | default dict) | sortAlpha }}
    {{- if hasKey (get $referencedResources "secrets" | default dict) $name -}}
      {{- $secret := get $ctx.Values.sealedSecrets $name -}}
      {{- if eq "true" (include "helpers.resources.isEnabled" (dict "value" $secret)) -}}
        {{- $annotationName := printf "checksum/sealed-secret-%s" $name -}}
        {{- if not (hasKey $reserved $annotationName) -}}
          {{- $_ := set $annotations $annotationName (sha256sum (($secret | toYaml) | trim)) -}}
        {{- end -}}
      {{- end -}}
    {{- end -}}
  {{- end -}}
{{- end -}}
{{- if $annotations -}}
{{ toYaml $annotations }}
{{- end -}}
{{- end -}}

{{/*
Render pod/container securityContext with optional generic defaults.

If mergeWithGeneric=true is set on the specific securityContext, generic keys are
merged first and the specific keys override them. Otherwise the specific value
replaces the generic default.
*/}}
{{- define "helpers.securityContext" -}}
{{- $ctx := .context -}}
{{- $specific := .securityContext -}}
{{- $generic := .genericSecurityContext -}}
{{- $final := dict -}}
{{- if and $specific (kindIs "map" $specific) (get $specific "mergeWithGeneric") $generic -}}
  {{- $final = mergeOverwrite $final ($generic | default dict) (omit $specific "mergeWithGeneric") -}}
{{- else if $specific -}}
  {{- if and (kindIs "map" $specific) (hasKey $specific "mergeWithGeneric") -}}
    {{- $final = omit $specific "mergeWithGeneric" -}}
  {{- else -}}
    {{- $final = $specific -}}
  {{- end -}}
{{- else if $generic -}}
  {{- $final = $generic -}}
{{- end -}}
{{- if $final }}
securityContext: {{- include "helpers.tplvalues.render" (dict "value" $final "context" $ctx) | nindent 2 }}
{{- end -}}
{{- end -}}

{{/*
Render imagePullSecrets for generated ServiceAccounts.

The general and local imagePullSecrets blocks support:
- includePlatformDefault: bool
- additional: [{name: regcred}] or ["regcred"]

The local value can also be provided directly as a list for convenience.
*/}}
{{- define "helpers.serviceAccounts.imagePullSecrets" -}}
{{- $ctx := .context -}}
{{- $general := .general | default dict -}}
{{- $value := .value | default dict -}}
{{- $generalConfig := get $general "imagePullSecrets" | default dict -}}
{{- $valueConfig := get $value "imagePullSecrets" -}}
{{- $includeDefault := false -}}
{{- if and (kindIs "map" $generalConfig) (hasKey $generalConfig "includePlatformDefault") -}}
  {{- $includeDefault = $generalConfig.includePlatformDefault -}}
{{- end -}}
{{- if and (kindIs "map" $valueConfig) (hasKey $valueConfig "includePlatformDefault") -}}
  {{- $includeDefault = $valueConfig.includePlatformDefault -}}
{{- end -}}
{{- $items := list -}}
{{- if and (kindIs "map" $generalConfig) (kindIs "slice" ($generalConfig.additional | default list)) -}}
  {{- $items = concat $items ($generalConfig.additional | default list) -}}
{{- end -}}
{{- if kindIs "slice" $valueConfig -}}
  {{- $items = concat $items $valueConfig -}}
{{- else if and (kindIs "map" $valueConfig) (kindIs "slice" ($valueConfig.additional | default list)) -}}
  {{- $items = concat $items ($valueConfig.additional | default list) -}}
{{- end -}}
{{- $names := list -}}
{{- if and $includeDefault $ctx.Values.serviceAccountDefaultImagePullSecretName -}}
  {{- $names = append $names $ctx.Values.serviceAccountDefaultImagePullSecretName -}}
{{- end -}}
{{- range $item := $items -}}
  {{- if kindIs "string" $item -}}
    {{- $names = append $names $item -}}
  {{- else if and (kindIs "map" $item) (hasKey $item "name") -}}
    {{- $names = append $names ($item.name | toString) -}}
  {{- end -}}
{{- end -}}
{{- $seen := dict -}}
{{- $rendered := list -}}
{{- range $name := $names -}}
  {{- $resolvedName := include "helpers.tplvalues.render" (dict "value" $name "context" $ctx) -}}
  {{- if and $resolvedName (not (hasKey $seen $resolvedName)) -}}
    {{- $_ := set $seen $resolvedName true -}}
    {{- $rendered = append $rendered (dict "name" $resolvedName) -}}
  {{- end -}}
{{- end -}}
{{- if $rendered }}
imagePullSecrets:
{{- range $entry := $rendered }}
  - name: {{ $entry.name | quote }}
{{- end -}}
{{- end -}}
{{- end -}}

{{- define "helpers.volumes.typed" -}}
{{- $ctx := .context -}}
{{- range .volumes -}}
{{- $name := .name -}}
{{- if $.literalName -}}
  {{- $name = quote $name -}}
{{- end -}}
{{- if eq .type "configMap" }}
- name: {{ $name }}
  configMap:
    {{- with .originalName }}
    name: {{ . }}
    {{- else }}
    name: {{ include "helpers.app.fullname" (dict "name" .name "context" $ctx) }}
    {{- end }}
    {{- with .defaultMode }}
    defaultMode: {{ . }}
    {{- end }}
    {{- with .items }}
    items: {{- include "helpers.tplvalues.render" (dict "value" . "context" $ctx) | nindent 6 }}
    {{- end }}
{{- else if eq .type "secret" }}
- name: {{ $name }}
  secret:
    {{- with .originalName }}
    secretName: {{ . }}
    {{- else }}
    secretName: {{ include "helpers.app.fullname" (dict "name" .name "context" $ctx) }}
    {{- end }}
    {{- with .items }}
    items: {{- include "helpers.tplvalues.render" (dict "value" . "context" $ctx) | nindent 6 }}
    {{- end }}
{{- else if eq .type "pvc" }}
- name: {{ $name }}
  persistentVolumeClaim:
    {{- with .originalName }}
    claimName: {{ . }}
    {{- else }}
    claimName: {{ include "helpers.app.fullname" (dict "name" .name "context" $ctx) }}
    {{- end }}
{{- else if eq .type "emptyDir" }}
- name: {{ $name }}
  {{- if or .sizeLimit .medium }}
  emptyDir:
    {{- if .sizeLimit }}
    sizeLimit: {{ .sizeLimit }}
    {{- end }}
    {{- if .medium }}
    medium: {{ .medium }}
    {{- end }}
  {{- else }}
  emptyDir: {}
  {{- end }}
{{- else if eq .type "projected" }}
- name: {{ $name }}
  projected:
    {{- with .defaultMode }}
    defaultMode: {{ . }}
    {{- end }}
    sources: {{- include "helpers.tplvalues.render" (dict "value" (.sources | default list) "context" $ctx) | nindent 6 }}
{{- end }}
{{- end -}}
{{- end -}}

{{- /* Resolve maps from generic to family to workload or container. Lists are handled separately. */ -}}
{{- define "helpers.volumes.resolveMaps" -}}
{{- $entries := dict -}}
{{- $scopeNames := list "generic" "workload family" "workload" -}}
{{- if eq .identity "mountPath" -}}
  {{- $scopeNames = list "generic" "workload family" "container" -}}
{{- end -}}
{{- range $index, $scope := .scopes -}}
  {{- $seen := dict -}}
  {{- range $field := $.fields -}}
    {{- $map := get $scope $field -}}
    {{- if kindIs "map" $map -}}
      {{- range $key, $entry := $map -}}
        {{- $path := printf "%s %s[%q]" (index $scopeNames $index) $field $key -}}
        {{- if hasKey $seen $key -}}
          {{- fail (printf "%s duplicates %s" $path (get $seen $key)) -}}
        {{- end -}}
        {{- $_ := set $seen $key $path -}}
        {{- if kindIs "invalid" $entry -}}
          {{- $_ := unset $entries $key -}}
        {{- else -}}
          {{- if and (hasKey $entry $.identity) (ne (get $entry $.identity) $key) -}}
            {{- fail (printf "%s: %s must match the map key" $path $.identity) -}}
          {{- end -}}
          {{- $entry = set (deepCopy $entry) $.identity $key -}}
          {{- $_ := set $entries $key (dict "field" $field "entry" $entry "path" $path) -}}
        {{- end -}}
      {{- end -}}
    {{- end -}}
  {{- end -}}
{{- end -}}
{{- toJson $entries -}}
{{- end -}}

{{- define "helpers.volumes.renderResolved" -}}
{{- $parts := .listParts -}}
{{- if and .entries $parts -}}
  {{- range $item := (join "\n" $parts | fromYamlArray) -}}
    {{- if and (kindIs "map" $item) (hasKey $item $.identity) -}}
      {{- $key := get $item $.identity | toString -}}
      {{- if hasKey $.entries $key -}}
        {{- fail (printf "%s map entry %q collides with a rendered list entry" $.kind $key) -}}
      {{- end -}}
    {{- end -}}
  {{- end -}}
{{- end -}}
{{- range $key, $volume := .entries -}}
  {{- if eq $volume.field "volumes" -}}
    {{- $parts = append $parts (include "helpers.volumes.typed" (dict "volumes" (list $volume.entry) "context" $.context "literalName" true) | trimPrefix "\n") -}}
  {{- else -}}
    {{- $item := printf "- %s: %s" $.identity (quote $key) -}}
    {{- with omit $volume.entry $.identity -}}
      {{- $item = print $item (include "helpers.tplvalues.render" (dict "value" . "context" $.context) | nindent 2) -}}
    {{- end -}}
    {{- $parts = append $parts $item -}}
  {{- end -}}
{{- end -}}
{{- if $parts }}{{ join "\n" $parts }}{{ else }}[]{{ end -}}
{{- end -}}

{{- define "helpers.volumes.resolve" -}}
{{- $ctx := .context -}}
{{- $scopes := list (.value | default dict) (.general | default dict) $ctx.Values.generic -}}
{{- $scopeNames := list "workload" "workload family" "generic" -}}
{{- $rawEntries := include "helpers.volumes.resolveMaps" (dict "scopes" (reverse $scopes) "fields" (list "volumes" "extraVolumes") "identity" "name") | fromJson -}}
{{- $entries := dict -}}
{{- $disabledNames := dict -}}
{{- range $key, $volume := $rawEntries -}}
  {{- if eq "true" (include "helpers.conditions.isDisabled" (dict "item" $volume.entry "context" $ctx "entry" $volume.path)) -}}
    {{- $_ := set $disabledNames $key true -}}
  {{- else -}}
    {{- $_ := set $entries $key (dict "field" $volume.field "entry" (omit $volume.entry "disabled")) -}}
  {{- end -}}
{{- end -}}
{{- $typedList := list -}}
{{- range $idx, $scope := $scopes -}}
  {{- if and (kindIs "slice" $scope.volumes) $scope.volumes -}}
    {{- range $i, $item := $scope.volumes -}}
      {{- if kindIs "map" $item -}}
        {{- $path := printf "%s volumes[%d]" (index $scopeNames $idx) $i -}}
        {{- if eq "true" (include "helpers.conditions.isDisabled" (dict "item" $item "context" $ctx "entry" $path)) -}}
          {{- if and (hasKey $item "name") (not (kindIs "invalid" (get $item "name"))) -}}
            {{- $volName := get $item "name" | toString -}}
            {{- if $volName -}}{{- $_ := set $disabledNames $volName true -}}{{- end -}}
          {{- end -}}
          {{- continue -}}
        {{- end -}}
        {{- $item = omit $item "disabled" -}}
      {{- end -}}
      {{- $typedList = append $typedList $item -}}
    {{- end -}}
  {{- end -}}
{{- end -}}
{{- $extraList := list -}}
{{- range $idx, $scope := $scopes -}}
  {{- if and (kindIs "slice" $scope.extraVolumes) $scope.extraVolumes -}}
    {{- range $i, $item := $scope.extraVolumes -}}
      {{- if kindIs "map" $item -}}
        {{- $path := printf "%s extraVolumes[%d]" (index $scopeNames $idx) $i -}}
        {{- if eq "true" (include "helpers.conditions.isDisabled" (dict "item" $item "context" $ctx "entry" $path)) -}}
          {{- if and (hasKey $item "name") (not (kindIs "invalid" (get $item "name"))) -}}
            {{- $volName := get $item "name" | toString -}}
            {{- if $volName -}}{{- $_ := set $disabledNames $volName true -}}{{- end -}}
          {{- end -}}
          {{- continue -}}
        {{- end -}}
        {{- $item = omit $item "disabled" -}}
      {{- end -}}
      {{- $extraList = append $extraList $item -}}
    {{- end -}}
  {{- end -}}
{{- end -}}
{{- toJson (dict "typedList" $typedList "extraList" $extraList "entries" $entries "disabledNames" $disabledNames) -}}
{{- end -}}

{{- define "helpers.volumes.validateMountRefs" -}}
{{- range $mount := (fromYamlArray .mountsYaml | default list) -}}
  {{- if and (kindIs "map" $mount) (hasKey $mount "name") (not (kindIs "invalid" (get $mount "name"))) -}}
    {{- $volName := get $mount "name" | toString -}}
    {{- if and (hasKey $.disabledNames $volName) (not (hasKey $.retainedNames $volName)) -}}
      {{- $mountPath := "" -}}
      {{- if and (hasKey $mount "mountPath") (not (kindIs "invalid" (get $mount "mountPath"))) -}}
        {{- $mountPath = get $mount "mountPath" | toString -}}
      {{- end -}}
      {{- fail (printf "workload %q container %q: volumeMount %q references volume %q which was disabled" $.workload $.container $mountPath $volName) -}}
    {{- end -}}
  {{- end -}}
{{- end -}}
{{- end -}}

{{- define "helpers.volumes.renderVolume" -}}
{{- $resolved := .resolved -}}
{{- if not $resolved -}}
  {{- $resolved = include "helpers.volumes.resolve" (dict "value" .value "general" .general "context" .context) | fromJson -}}
{{- end -}}
{{- $parts := list -}}
{{- with $resolved.typedList -}}
  {{- $typed := include "helpers.volumes.typed" (dict "volumes" . "context" $.context) | trimPrefix "\n" -}}
  {{- if $typed -}}{{- $parts = append $parts $typed -}}{{- end -}}
{{- end -}}
{{- with $resolved.extraList -}}
  {{- $raw := include "helpers.tplvalues.render" (dict "value" . "context" $.context) -}}
  {{- if $raw -}}{{- $parts = append $parts $raw -}}{{- end -}}
{{- end -}}
{{- include "helpers.volumes.renderResolved" (dict "entries" $resolved.entries "listParts" $parts "identity" "name" "kind" "volume" "context" .context) -}}
{{- end -}}

{{- define "helpers.volumes.renderVolumeMounts" -}}
{{- $ctx := .context -}}
{{- $scopes := list (.value | default dict) (.general | default dict) $ctx.Values.generic -}}
{{- $scopeNames := list "container" "workload family" "generic" -}}
{{- $rawEntries := include "helpers.volumes.resolveMaps" (dict "scopes" (reverse $scopes) "fields" (list "volumeMounts") "identity" "mountPath") | fromJson -}}
{{- $entries := dict -}}
{{- range $key, $mount := $rawEntries -}}
  {{- if ne "true" (include "helpers.conditions.isDisabled" (dict "item" $mount.entry "context" $ctx "entry" $mount.path)) -}}
    {{- $_ := set $entries $key (dict "field" $mount.field "entry" (omit $mount.entry "disabled")) -}}
  {{- end -}}
{{- end -}}
{{- $parts := list -}}
{{- range $idx, $scope := $scopes -}}
  {{- if and (kindIs "slice" $scope.volumeMounts) $scope.volumeMounts -}}
    {{- $filtered := list -}}
    {{- range $i, $item := $scope.volumeMounts -}}
      {{- if kindIs "map" $item -}}
        {{- $path := printf "%s volumeMounts[%d]" (index $scopeNames $idx) $i -}}
        {{- if eq "true" (include "helpers.conditions.isDisabled" (dict "item" $item "context" $ctx "entry" $path)) -}}
          {{- continue -}}
        {{- end -}}
        {{- $item = omit $item "disabled" -}}
      {{- end -}}
      {{- $filtered = append $filtered $item -}}
    {{- end -}}
    {{- with $filtered -}}
      {{- $rendered := include "helpers.tplvalues.render" (dict "value" . "context" $ctx) -}}
      {{- if $rendered -}}{{- $parts = append $parts $rendered -}}{{- end -}}
    {{- end -}}
  {{- end -}}
  {{- if and (kindIs "slice" $scope.extraVolumeMounts) $scope.extraVolumeMounts -}}
    {{- $parts = append $parts (include "helpers.tplvalues.render" (dict "value" $scope.extraVolumeMounts "context" $ctx)) -}}
  {{- end -}}
{{- end -}}
{{- include "helpers.volumes.renderResolved" (dict "entries" $entries "listParts" $parts "identity" "mountPath" "kind" "volumeMount" "context" $ctx) -}}
{{- end -}}

{{- define "helpers.pod" -}}
{{- $ := .context -}}
{{- $general := .general | default dict -}}
{{- $extraLabels := .extraLabels | default dict -}}
{{- $usePredefinedAffinity := $.Values.generic.usePredefinedAffinity -}}
{{- if ne $general.usePredefinedAffinity nil }}{{- $usePredefinedAffinity = $general.usePredefinedAffinity -}}{{- end -}}
{{- $name := .name -}}
{{- $diagnosticEnabled := false -}}
{{- if $.Values.diagnosticMode -}}
{{- $diagnosticEnabled = or $.Values.diagnosticMode.enabled $.Values.diagnosticMode.enbled -}}
{{- end -}}
{{- with .value -}}
{{- $resolvedVolumes := include "helpers.volumes.resolve" (dict "value" . "general" $general "context" $) | fromJson -}}
{{- $renderedVolumes := include "helpers.volumes.renderVolume" (dict "resolved" $resolvedVolumes "context" $) -}}
{{- $retainedVolumeNames := dict -}}
{{- if $resolvedVolumes.disabledNames -}}
  {{- range $vol := (fromYamlArray $renderedVolumes | default list) -}}
    {{- if and (kindIs "map" $vol) (hasKey $vol "name") (not (kindIs "invalid" (get $vol "name"))) -}}
      {{- $_ := set $retainedVolumeNames (get $vol "name" | toString) true -}}
    {{- end -}}
  {{- end -}}
{{- end -}}
{{- $serviceAccountName := "" -}}
{{- if .serviceAccountName -}}
{{- $serviceAccountName = include "helpers.tplvalues.render" (dict "value" .serviceAccountName "context" $) -}}
{{- else if $.Values.generic.serviceAccountName -}}
{{- $serviceAccountName = include "helpers.tplvalues.render" (dict "value" $.Values.generic.serviceAccountName "context" $) -}}
{{- end -}}
{{- if $serviceAccountName }}
{{- if and (kindIs "map" $.Values.serviceAccount) (hasKey $.Values.serviceAccount $serviceAccountName) }}
serviceAccountName: {{ include "helpers.app.fullname" (dict "name" $serviceAccountName "context" $) }}
{{- else }}
serviceAccountName: {{ $serviceAccountName }}
{{- end }}
{{- end }}
{{- if hasKey . "automountServiceAccountToken" }}
automountServiceAccountToken: {{ .automountServiceAccountToken }}
{{- else if and $.Values.generic (hasKey $.Values.generic "automountServiceAccountToken") }}
automountServiceAccountToken: {{ $.Values.generic.automountServiceAccountToken }}
{{- end }}
{{- if hasKey . "enableServiceLinks" }}
enableServiceLinks: {{ .enableServiceLinks }}
{{- else if hasKey $general "enableServiceLinks" }}
enableServiceLinks: {{ $general.enableServiceLinks }}
{{- else if hasKey ($.Values.generic | default dict) "enableServiceLinks" }}
enableServiceLinks: {{ $.Values.generic.enableServiceLinks }}
{{- end }}
{{- if .hostAliases }}
hostAliases: {{- include "helpers.tplvalues.render" (dict "value" .hostAliases "context" $) | nindent 2 }}
{{- else if $.Values.generic.hostAliases }}
hostAliases: {{- include "helpers.tplvalues.render" (dict "value" $.Values.generic.hostAliases "context" $) | nindent 2 }}
{{- end }}
{{- if .affinity }}
affinity: {{- include "helpers.tplvalues.render" (dict "value" .affinity "context" $) | nindent 2 }}
{{- else if $general.affinity }}
affinity: {{- include "helpers.tplvalues.render" (dict "value" $general.affinity "context" $) | nindent 2 }}
{{- else if $usePredefinedAffinity }}
{{- if or $.Values.nodeAffinityPreset.type $.Values.podAffinityPreset $.Values.podAntiAffinityPreset }}
affinity:
  {{- with $.Values.nodeAffinityPreset.type }}
  nodeAffinity: {{- include "helpers.affinities.nodes" (dict "type" . "key" $.Values.nodeAffinityPreset.key "values" $.Values.nodeAffinityPreset.values "context" $) | nindent 4 }}
  {{- end }}
  {{- with $.Values.podAffinityPreset }}
  podAffinity: {{- include "helpers.affinities.pods" (dict "type" . "extraLabels" $extraLabels "context" $) | nindent 4 }}
  {{- end }}
  {{- with $.Values.podAntiAffinityPreset }}
  podAntiAffinity: {{- include "helpers.affinities.pods" (dict "type" . "extraLabels" $extraLabels "context" $) | nindent 4 }}
  {{- end }}
{{- end }}
{{- end }}
{{- $topologySpreadConstraints := $.Values.generic.topologySpreadConstraints -}}
{{- if ne $general.topologySpreadConstraints nil }}{{- $topologySpreadConstraints = $general.topologySpreadConstraints -}}{{- end -}}
{{- if ne .topologySpreadConstraints nil }}{{- $topologySpreadConstraints = .topologySpreadConstraints -}}{{- end -}}
{{- with $topologySpreadConstraints }}
topologySpreadConstraints: {{- include "helpers.tplvalues.render" (dict "value" . "context" $) | nindent 2 }}
{{- end }}
{{- if .priorityClassName }}
priorityClassName: {{ .priorityClassName }}
{{- else if $.Values.generic.priorityClassName }}
priorityClassName: {{ $.Values.generic.priorityClassName }}
{{- end }}
{{- if .dnsPolicy }}
dnsPolicy: {{ .dnsPolicy }}
{{- else if $.Values.generic.dnsPolicy }}
dnsPolicy: {{ $.Values.generic.dnsPolicy }}
{{- end }}
{{- if .dnsConfig }}
dnsConfig: {{- include "helpers.tplvalues.render" (dict "value" .dnsConfig "context" $) | nindent 2 }}
{{- else if $.Values.generic.dnsConfig }}
dnsConfig: {{- include "helpers.tplvalues.render" (dict "value" $.Values.generic.dnsConfig "context" $) | nindent 2 }}
{{- end }}
{{- with .restartPolicy }}
restartPolicy: {{ . }}
{{- end }}
{{- if .nodeSelector }}
nodeSelector: {{- include "helpers.tplvalues.render" (dict "value" .nodeSelector "context" $) | nindent 2 }}
{{- else if $.Values.generic.nodeSelector }}
nodeSelector: {{- include "helpers.tplvalues.render" (dict "value" $.Values.generic.nodeSelector "context" $) | nindent 2 }}
{{- end }}
{{- with .tolerations | default $.Values.generic.tolerations }}
tolerations: {{- include "helpers.tplvalues.render" (dict "value" . "context" $) | nindent 2 }}
{{- end }}
{{- include "helpers.securityContext" (dict "securityContext" .securityContext "genericSecurityContext" $.Values.generic.podSecurityContext "context" $) }}
{{- if or $.Values.imagePullSecrets $.Values.generic.extraImagePullSecrets .imagePullSecrets .extraImagePullSecrets }}
imagePullSecrets:
{{- range $sName := keys $.Values.imagePullSecrets | sortAlpha }}
- name: {{ $sName }}
{{- end }}
{{- with .imagePullSecrets }}{{ include "helpers.tplvalues.render" (dict "value" . "context" $) | nindent 0 }}{{- end }}
{{- with .extraImagePullSecrets }}{{ include "helpers.tplvalues.render" (dict "value" . "context" $) | nindent 0 }}{{- end }}
{{- with $.Values.generic.extraImagePullSecrets }}{{ include "helpers.tplvalues.render" (dict "value" . "context" $) | nindent 0 }}{{- end }}
{{- end }}
{{- if .terminationGracePeriodSeconds }}
terminationGracePeriodSeconds: {{ .terminationGracePeriodSeconds }}
{{- end }}
{{- $initContainers := fromYamlArray (include "helpers.workloads.containerEntries" (dict "value" .initContainers)) | default list -}}
{{- if $initContainers }}
initContainers:
{{- range $index, $container := $initContainers }}
  {{- $containerName := get $container "name" -}}
  {{- $resolvedContainerName := printf "%s-init-%d" $name $index -}}
  {{- if $containerName -}}
    {{- $resolvedContainerName = include "helpers.tplvalues.render" (dict "value" $containerName "context" $) -}}
  {{- end }}
- name: {{ $resolvedContainerName }}
  image: {{ include "helpers.workloads.containerImage" (dict "container" $container "context" $) }}
  imagePullPolicy: {{ get $container "imagePullPolicy" | default $.Values.defaultImagePullPolicy }}
  {{- if get $container "stdin" }}
  stdin: {{ get $container "stdin" }}
  {{- end }}
  {{- if get $container "tty" }}
  tty: {{ get $container "tty" }}
  {{- end }}
  {{- with (include "helpers.workloads.containerPolicies" (dict "container" $container "context" $)) }}
  {{- . | trim | nindent 2 }}
  {{- end }}
  {{- include "helpers.securityContext" (dict "securityContext" (get $container "securityContext") "genericSecurityContext" $.Values.generic.containerSecurityContext "context" $) | nindent 2 }}
  {{- if $diagnosticEnabled }}
  args: {{- include "helpers.tplvalues.render" (dict "value" $.Values.diagnosticMode.args "context" $) | nindent 2 }}
  {{- else if (get $container "args") }}
  args: {{- include "helpers.tplvalues.render" (dict "value" (get $container "args") "context" $) | nindent 2 }}
  {{- end }}
  {{- if $diagnosticEnabled }}
  command: {{- include "helpers.tplvalues.render" (dict "value" $.Values.diagnosticMode.command "context" $) | nindent 2 }}
  {{- else if (get $container "command") }}
    {{- if typeIs "string" (get $container "command") }}
  command: {{ printf "[\"%s\"]" (join "\", \"" (without (splitList " " (get $container "command")) "")) }}
    {{- else }}
  command: {{- include "helpers.tplvalues.render" (dict "value" (get $container "command") "context" $) | nindent 2 }}
    {{- end }}
  {{- end }}
{{ include "helpers.workloads.renderEnvironment" (dict "value" $container "general" $general "context" $ "init" true) }}
  {{- with (get $container "ports") }}
  ports: {{- include "helpers.tplvalues.render" (dict "value" . "context" $) | nindent 2 }}
  {{- end }}
  {{- with (get $container "lifecycle") }}
  lifecycle: {{- include "helpers.tplvalues.render" (dict "value" . "context" $) | nindent 4 }}
  {{- end }}
  {{- with (get $container "startupProbe") }}
  startupProbe: {{- include "helpers.tplvalues.render" (dict "value" . "context" $) | nindent 4 }}
  {{- end }}
  {{- with (get $container "livenessProbe") }}
  livenessProbe: {{- include "helpers.tplvalues.render" (dict "value" . "context" $) | nindent 4 }}
  {{- end }}
  {{- with (get $container "readinessProbe") }}
  readinessProbe: {{- include "helpers.tplvalues.render" (dict "value" . "context" $) | nindent 4 }}
  {{- end }}
  {{- $containerResources := get $container "resources" -}}
  {{- if $containerResources }}
  resources: {{- include "helpers.tplvalues.render" (dict "value" $containerResources "context" $) | nindent 4 }}
  {{- else if $general.resources }}
  resources: {{- include "helpers.tplvalues.render" (dict "value" $general.resources "context" $) | nindent 4 }}
  {{- else if $.Values.generic.resources }}
  resources: {{- include "helpers.tplvalues.render" (dict "value" $.Values.generic.resources "context" $) | nindent 4 }}
  {{- end }}
  {{- $renderedMounts := include "helpers.volumes.renderVolumeMounts" (dict "value" $container "general" $general "context" $) -}}
  {{- if $resolvedVolumes.disabledNames -}}
    {{- $_ := include "helpers.volumes.validateMountRefs" (dict "mountsYaml" $renderedMounts "disabledNames" $resolvedVolumes.disabledNames "retainedNames" $retainedVolumeNames "workload" $name "container" $resolvedContainerName) -}}
  {{- end }}
  volumeMounts: {{- $renderedMounts | nindent 4 }}
{{- end }}
{{- end }}
{{- $containers := fromYamlArray (include "helpers.workloads.containerEntries" (dict "value" .containers)) | default list -}}
{{- if $containers }}
containers:
{{- range $index, $container := $containers }}
  {{- $containerName := get $container "name" -}}
  {{- $resolvedContainerName := printf "%s-%d" $name $index -}}
  {{- if $containerName -}}
    {{- $resolvedContainerName = include "helpers.tplvalues.render" (dict "value" $containerName "context" $) -}}
  {{- end }}
- name: {{ $resolvedContainerName }}
  image: {{ include "helpers.workloads.containerImage" (dict "container" $container "context" $) }}
  imagePullPolicy: {{ get $container "imagePullPolicy" | default $.Values.defaultImagePullPolicy }}
  {{- if get $container "stdin" }}
  stdin: {{ get $container "stdin" }}
  {{- end }}
  {{- if get $container "tty" }}
  tty: {{ get $container "tty" }}
  {{- end }}
  {{- with (include "helpers.workloads.containerPolicies" (dict "container" $container "context" $)) }}
  {{- . | trim | nindent 2 }}
  {{- end }}
  {{- include "helpers.securityContext" (dict "securityContext" (get $container "securityContext") "genericSecurityContext" $.Values.generic.containerSecurityContext "context" $) | nindent 2 }}
  {{- if $diagnosticEnabled }}
  args: {{- include "helpers.tplvalues.render" (dict "value" $.Values.diagnosticMode.args "context" $) | nindent 2 }}
  {{- else if (get $container "args") }}
  args: {{- include "helpers.tplvalues.render" (dict "value" (get $container "args") "context" $) | nindent 2 }}
  {{- end }}
  {{- if $diagnosticEnabled }}
  command: {{- include "helpers.tplvalues.render" (dict "value" $.Values.diagnosticMode.command "context" $) | nindent 2 }}
  {{- else if (get $container "command") }}
    {{- if typeIs "string" (get $container "command") }}
  command: {{ printf "[\"%s\"]" (join "\", \"" (without (splitList " " (get $container "command")) "")) }}
    {{- else }}
  command: {{- include "helpers.tplvalues.render" (dict "value" (get $container "command") "context" $) | nindent 2 }}
    {{- end }}
  {{- end }}
{{ include "helpers.workloads.renderEnvironment" (dict "value" $container "general" $general "context" $) }}
  {{- with (get $container "ports") }}
  ports: {{- include "helpers.tplvalues.render" (dict "value" . "context" $) | nindent 2 }}
  {{- end }}
  {{- with (get $container "lifecycle") }}
  lifecycle: {{- include "helpers.tplvalues.render" (dict "value" . "context" $) | nindent 4 }}
  {{- end }}
  {{- with (get $container "startupProbe") }}
  startupProbe: {{- include "helpers.tplvalues.render" (dict "value" . "context" $) | nindent 4 }}
  {{- end }}
  {{- with (get $container "livenessProbe") }}
  livenessProbe: {{- include "helpers.tplvalues.render" (dict "value" . "context" $) | nindent 4 }}
  {{- end }}
  {{- with (get $container "readinessProbe") }}
  readinessProbe: {{- include "helpers.tplvalues.render" (dict "value" . "context" $) | nindent 4 }}
  {{- end }}
  {{- $containerResources := get $container "resources" -}}
  {{- if $containerResources }}
  resources: {{- include "helpers.tplvalues.render" (dict "value" $containerResources "context" $) | nindent 4 }}
  {{- else if $general.resources }}
  resources: {{- include "helpers.tplvalues.render" (dict "value" $general.resources "context" $) | nindent 4 }}
  {{- else if $.Values.generic.resources }}
  resources: {{- include "helpers.tplvalues.render" (dict "value" $.Values.generic.resources "context" $) | nindent 4 }}
  {{- end }}
  {{- $renderedMounts := include "helpers.volumes.renderVolumeMounts" (dict "value" $container "general" $general "context" $) -}}
  {{- if $resolvedVolumes.disabledNames -}}
    {{- $_ := include "helpers.volumes.validateMountRefs" (dict "mountsYaml" $renderedMounts "disabledNames" $resolvedVolumes.disabledNames "retainedNames" $retainedVolumeNames "workload" $name "container" $resolvedContainerName) -}}
  {{- end }}
  volumeMounts: {{- $renderedMounts | nindent 4 }}
{{- end }}
{{- end }}
volumes: {{- $renderedVolumes | nindent 2 }}
{{- end }}
{{- end -}}
