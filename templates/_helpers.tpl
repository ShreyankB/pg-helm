{{/*
Require that a value is present before quantity parsing.
*/}}
{{- define "puppygraph.requireQuantityValue" -}}
{{- $field := .field -}}
{{- if not .present -}}
{{- fail (printf "Invalid config: %s must be set" $field) -}}
{{- end -}}
{{- $value := trim (printf "%v" .value) -}}
{{- if or (eq $value "") (eq $value "<nil>") (eq $value "<no value>") -}}
{{- fail (printf "Invalid config: %s must be set" $field) -}}
{{- end -}}
{{- $value -}}
{{- end }}

{{/*
Parse a Kubernetes quantity into base units.
*/}}
{{- define "puppygraph.parseKubernetesQuantity" -}}
{{- $field := .field -}}
{{- $value := include "puppygraph.requireQuantityValue" . -}}
{{- $pattern := "^[-+]?(?:(?:[0-9]+(?:\\.[0-9]*)?|\\.[0-9]+)(?:Ki|Mi|Gi|Ti|Pi|Ei|n|u|m|k|M|G|T|P|E)?|(?:[0-9]+(?:\\.[0-9]*)?|\\.[0-9]+)[eE][-+]?[0-9]+)$" -}}
{{- if not (regexMatch $pattern $value) -}}
{{- fail (printf "Invalid config: %s=%q must use a valid Kubernetes quantity." $field $value) -}}
{{- end -}}
{{- $numberPattern := "^[-+]?(?:[0-9]+(?:\\.[0-9]*)?|\\.[0-9]+)(?:[eE][-+]?[0-9]+)?" -}}
{{- $numberPart := regexFind $numberPattern $value -}}
{{- $suffix := trimPrefix $numberPart $value -}}
{{- $numericValue := float64 $numberPart -}}
{{- $multiplier := 1.0 -}}
{{- if eq $suffix "n" -}}
{{- $multiplier = 0.000000001 -}}
{{- else if eq $suffix "u" -}}
{{- $multiplier = 0.000001 -}}
{{- else if eq $suffix "m" -}}
{{- $multiplier = 0.001 -}}
{{- else if eq $suffix "" -}}
{{- $multiplier = 1.0 -}}
{{- else if eq $suffix "k" -}}
{{- $multiplier = 1000.0 -}}
{{- else if eq $suffix "M" -}}
{{- $multiplier = 1000000.0 -}}
{{- else if eq $suffix "G" -}}
{{- $multiplier = 1000000000.0 -}}
{{- else if eq $suffix "T" -}}
{{- $multiplier = 1000000000000.0 -}}
{{- else if eq $suffix "P" -}}
{{- $multiplier = 1000000000000000.0 -}}
{{- else if eq $suffix "E" -}}
{{- $multiplier = 1000000000000000000.0 -}}
{{- else if eq $suffix "Ki" -}}
{{- $multiplier = 1024.0 -}}
{{- else if eq $suffix "Mi" -}}
{{- $multiplier = 1048576.0 -}}
{{- else if eq $suffix "Gi" -}}
{{- $multiplier = 1073741824.0 -}}
{{- else if eq $suffix "Ti" -}}
{{- $multiplier = 1099511627776.0 -}}
{{- else if eq $suffix "Pi" -}}
{{- $multiplier = 1125899906842624.0 -}}
{{- else if eq $suffix "Ei" -}}
{{- $multiplier = 1152921504606846976.0 -}}
{{- else -}}
{{- fail (printf "Invalid config: %s=%q must use a valid Kubernetes quantity." $field $value) -}}
{{- end -}}
{{- printf "%.15g" (mulf $numericValue $multiplier) -}}
{{- end }}

{{/*
Validate that a storage quantity is at least 20Gi.
*/}}
{{- define "puppygraph.validateStorageSize" -}}
{{- $field := .field -}}
{{- $size := include "puppygraph.requireQuantityValue" . -}}
{{- $minimumBytes := 21474836480.0 -}}
{{- $sizeBytes := float64 (include "puppygraph.parseKubernetesQuantity" (dict "field" $field "present" true "value" $size)) -}}
{{- if lt $sizeBytes $minimumBytes -}}
{{- fail (printf "Invalid config: %s=%q must be at least 20Gi." $field $size) -}}
{{- end -}}
{{- end }}

{{/*
Validate that a CPU quantity is at least 2 cores.
*/}}
{{- define "puppygraph.validateMinimumCpu" -}}
{{- $field := .field -}}
{{- $value := include "puppygraph.requireQuantityValue" . -}}
{{- $cpuCores := float64 (include "puppygraph.parseKubernetesQuantity" (dict "field" $field "present" true "value" $value)) -}}
{{- if lt $cpuCores 2.0 -}}
{{- fail (printf "Invalid config: %s=%q must be at least 2 cores." $field $value) -}}
{{- end -}}
{{- end }}

{{/*
Validate that a memory quantity is at least .minimumGi (default 6).
*/}}
{{- define "puppygraph.validateMinimumMemory" -}}
{{- $field := .field -}}
{{- $value := include "puppygraph.requireQuantityValue" . -}}
{{- $minimumGi := default 6 .minimumGi -}}
{{- $minimumBytes := mulf (float64 $minimumGi) 1073741824.0 -}}
{{- $memoryBytes := float64 (include "puppygraph.parseKubernetesQuantity" (dict "field" $field "present" true "value" $value)) -}}
{{- if lt $memoryBytes $minimumBytes -}}
{{- fail (printf "Invalid config: %s=%q must be at least %dGi." $field $value (int $minimumGi)) -}}
{{- end -}}
{{- end }}

{{/*
Deployment mode: "cluster" or "single-node".
*/}}
{{- define "puppygraph.deploymentMode" -}}
{{- $mode := default "cluster" .Values.deploymentMode -}}
{{- if not (has $mode (list "cluster" "single-node")) -}}
{{- fail (printf "Invalid config: deploymentMode=%q must be \"cluster\" or \"single-node\"." $mode) -}}
{{- end -}}
{{- $mode -}}
{{- end }}

{{/*
Validate storage, resource requests and env for single-node mode. The role and path variables
are what make the image start in single-node mode, so the chart owns them.
*/}}
{{- define "puppygraph.validateSingleNode" -}}
{{- $storage := default (dict) .Values.singleNode.storage -}}
{{- include "puppygraph.validateStorageSize" (dict "field" "singleNode.storage.size" "present" (hasKey $storage "size") "value" (index $storage "size")) -}}
{{- $requests := default (dict) (index (default (dict) .Values.singleNode.resources) "requests") -}}
{{- include "puppygraph.validateMinimumCpu" (dict "field" "singleNode.resources.requests.cpu" "present" (hasKey $requests "cpu") "value" (index $requests "cpu")) -}}
{{- include "puppygraph.validateMinimumMemory" (dict "field" "singleNode.resources.requests.memory" "present" (hasKey $requests "memory") "value" (index $requests "memory") "minimumGi" 8) -}}
{{- $commonEnv := default (dict) .Values.env.common -}}
{{- $singleNodeEnv := default (dict) .Values.env.singleNode -}}
{{- range $key := list "CONTROLPLANE" "LEADER" "COMPUTE_NODE" "CONTROLPLANE_ADDR" "CONTROLPLANE_REGISTRY_STORAGEPATH" "STORAGE_PATH_ROOT" "SCRATCH_PATH_ROOT" -}}
{{- if or (hasKey $commonEnv $key) (hasKey $singleNodeEnv $key) -}}
{{- fail (printf "Invalid config: %s is set by the chart in single-node mode and cannot be set in env.common or env.singleNode." $key) -}}
{{- end -}}
{{- end -}}
{{- end }}

{{/*
Refuse to move a live release between deployment modes: the other mode's StatefulSets would be
deleted and the new pods would start on empty volumes. lookup is empty under helm template.
*/}}
{{- define "puppygraph.rejectDeploymentModeChange" -}}
{{- $others := list (include "puppygraph.singleNodeName" .) -}}
{{- if eq (include "puppygraph.deploymentMode" .) "single-node" -}}
{{- $others = list (include "puppygraph.controlplaneName" .) (include "puppygraph.leaderName" .) (include "puppygraph.computeName" .) -}}
{{- end -}}
{{- range $name := $others -}}
{{- if lookup "apps/v1" "StatefulSet" $.Release.Namespace $name -}}
{{- fail (printf "Invalid config: StatefulSet %s/%s belongs to a different deploymentMode. Switching modes is not an in-place upgrade; uninstall the release first." $.Release.Namespace $name) -}}
{{- end -}}
{{- end -}}
{{- end }}

{{/*
Validate storage size and minimum resource requests for leader and compute.
*/}}
{{- define "puppygraph.validateResourceRequests" -}}
{{- $storage := default (dict) .Values.storage -}}
{{- include "puppygraph.validateStorageSize" (dict "field" "storage.size" "present" (hasKey $storage "size") "value" (index $storage "size")) -}}
{{- $leaderRequests := default (dict) (index (default (dict) .Values.leader.resources) "requests") -}}
{{- include "puppygraph.validateMinimumCpu" (dict "field" "leader.resources.requests.cpu" "present" (hasKey $leaderRequests "cpu") "value" (index $leaderRequests "cpu")) -}}
{{- include "puppygraph.validateMinimumMemory" (dict "field" "leader.resources.requests.memory" "present" (hasKey $leaderRequests "memory") "value" (index $leaderRequests "memory")) -}}
{{- $computeRequests := default (dict) (index (default (dict) .Values.compute.resources) "requests") -}}
{{- include "puppygraph.validateMinimumCpu" (dict "field" "compute.resources.requests.cpu" "present" (hasKey $computeRequests "cpu") "value" (index $computeRequests "cpu")) -}}
{{- include "puppygraph.validateMinimumMemory" (dict "field" "compute.resources.requests.memory" "present" (hasKey $computeRequests "memory") "value" (index $computeRequests "memory")) -}}
{{- end }}

{{/*
Expand the name of the chart.
*/}}
{{- define "puppygraph.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "puppygraph.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | default "puppy" | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "puppygraph.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "puppygraph.labels" -}}
helm.sh/chart: {{ include "puppygraph.chart" . }}
{{ include "puppygraph.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "puppygraph.selectorLabels" -}}
app.kubernetes.io/name: {{ include "puppygraph.name" . }}
# app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "puppygraph.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "puppygraph.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
Create a name for the leader StatefulSet
*/}}
{{- define "puppygraph.leaderName" -}}
{{- printf "%s-leader" (include "puppygraph.fullname" .) | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a name for the compute StatefulSet
*/}}
{{- define "puppygraph.computeName" -}}
{{- printf "%s-compute" (include "puppygraph.fullname" .) | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a name for the controlplane StatefulSet
*/}}
{{- define "puppygraph.controlplaneName" -}}
{{- printf "%s-controlplane" (include "puppygraph.fullname" .) | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a name for the single-node StatefulSet
*/}}
{{- define "puppygraph.singleNodeName" -}}
{{- printf "%s-single-node" (include "puppygraph.fullname" .) | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a name for the single-node Service
*/}}
{{- define "puppygraph.singleNodeServiceName" -}}
{{- printf "%s-single-node-service" (include "puppygraph.fullname" .) | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a name for the leader Service
*/}}
{{- define "puppygraph.leaderServiceName" -}}
{{- printf "%s-leader-service" (include "puppygraph.fullname" .) | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a name for the compute Service
*/}}
{{- define "puppygraph.computeServiceName" -}}
{{- printf "%s-compute-service" (include "puppygraph.fullname" .) | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a name for the controlplane Service
*/}}
{{- define "puppygraph.controlplaneServiceName" -}}
{{- printf "%s-controlplane-service" (include "puppygraph.fullname" .) | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a name for the query Service (bolt access to leaders)
*/}}
{{- define "puppygraph.queryServiceName" -}}
{{- printf "%s-query-service" (include "puppygraph.fullname" .) | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a name for ConfigMaps
*/}}
{{- define "puppygraph.configMapName" -}}
{{- printf "%s-config" (include "puppygraph.fullname" $) | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a name for Secret
*/}}
{{- define "puppygraph.secretName" -}}
{{- printf "%s-secrets" (include "puppygraph.fullname" $) | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a name for StorageClass
*/}}
{{- define "puppygraph.storageClassName" -}}
{{- if .Values.storage.name }}
{{- .Values.storage.name -}}
{{- else if .Values.storage.provisioner }}
{{- printf "%s-storage" (include "puppygraph.fullname" $) | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- "" }}
{{- end }}
{{- end }}

{{/*
Generate the name of the secret for a catalog.
*/}}
{{- define "catalog.secretName" -}}
{{- $safeName := .name | replace " " "-" | replace "_" "-" | lower }}
{{- printf "%s-%s-catalog" .Release.Name $safeName | trunc 63 | trimSuffix "-" }}
{{- end -}}

{{/*
Generate the healthz path with BASE_PATH prefix if set.
*/}}
{{- define "puppygraph.healthzPath" -}}
{{- $basePath := "" -}}
{{- $roleEnv := default (dict) .Values.env.leader -}}
{{- if eq (include "puppygraph.deploymentMode" .) "single-node" -}}
{{- $roleEnv = default (dict) .Values.env.singleNode -}}
{{- end -}}
{{- $roleBasePath := index $roleEnv "BASE_PATH" -}}
{{- if $roleBasePath -}}
{{- $basePath = $roleBasePath -}}
{{- else if .Values.env.common.BASE_PATH -}}
{{- $basePath = .Values.env.common.BASE_PATH -}}
{{- end -}}
{{- if $basePath -}}
{{- $basePath | trimSuffix "/" }}/healthz
{{- else -}}
/healthz
{{- end -}}
{{- end -}}

{{/*
Credential lines shared by the NOTES for both deployment modes.
*/}}
{{- define "puppygraph.notesCredentials" -}}
{{- if .Values.secrets.existingSecretName -}}
Credentials from Secret: {{ .Values.secrets.existingSecretName }}
{{- else if .Values.secrets.create -}}
Username: {{ .Values.secrets.PUPPYGRAPH_USERNAME }}
Password: {{ .Values.secrets.PUPPYGRAPH_PASSWORD }}
{{- else -}}
Credentials are not configured (set secrets.existingSecretName or secrets.create).
{{- end -}}
{{- end }}
