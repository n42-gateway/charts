{{/* * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * *
  *
  *  Name (defaults to "n42-gateway") and a fully qualified name
  *  (defaults to "<release>-n42-gateway") of controller and a variant with `.Values.defaultBackend.name`
  *  for the default backend.
  *
  *  We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
  *  If release name contains the chart name, it will be used as a full name.
  *
  */}}
{{- define "n42-gateway.name" -}}
  {{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "n42-gateway.fullname" -}}
  {{- if .Values.fullnameOverride }}
    {{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
  {{- else }}
    {{- $name := default .Chart.Name .Values.nameOverride }}
    {{- if contains $name .Release.Name }}
      {{- .Release.Name | trunc 63 | trimSuffix "-" }}
    {{- else if eq .Release.Name "n42" }}
      {{- $name | trunc 63 | trimSuffix "-" }}
    {{- else }}
      {{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
    {{- end }}
  {{- end }}
{{- end }}

{{- define "n42-gateway.defaultBackend.name" -}}
  {{- printf "%s-%s" (default .Chart.Name .Values.chartnameOverride) .Values.defaultBackend.name | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "n42-gateway.defaultBackend.fullname" -}}
  {{- $name := default .Chart.Name .Values.nameOverride }}
  {{- if contains $name .Release.Name }}
    {{- printf "%s-%s" .Release.Name .Values.defaultBackend.name | trunc 63 | trimSuffix "-" }}
  {{- else }}
    {{- printf "%s-%s-%s" .Release.Name $name .Values.defaultBackend.name | trunc 63 | trimSuffix "-" }}
  {{- end }}
{{- end }}


{{/* * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * *
  *
  *  Common and selector labels
  *
  *  We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
  *
  */}}
{{- define "n42-gateway.chart" -}}
  {{- printf "%s-%s" (default .Chart.Name .Values.chartnameOverride) .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "n42-gateway.labels" -}}
helm.sh/chart: {{ include "n42-gateway.chart" . }}
{{ include "n42-gateway.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/* need to update NOTES.txt whenever update these labels */}}
{{- define "n42-gateway.selectorLabels" -}}
app.kubernetes.io/name: {{ include "n42-gateway.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{- define "n42-gateway.defaultBackend.labels" -}}
helm.sh/chart: {{ include "n42-gateway.chart" . }}
{{ include "n42-gateway.defaultBackend.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{- define "n42-gateway.defaultBackend.selectorLabels" -}}
app.kubernetes.io/name: {{ include "n42-gateway.defaultBackend.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}


{{/* * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * *
  *
  *  Create the name of the service account to use
  *
  */}}
{{- define "n42-gateway.serviceAccountName" -}}
  {{- if .Values.serviceAccount.create }}
    {{- default (include "n42-gateway.fullname" .) .Values.serviceAccount.name }}
  {{- else }}
    {{- default "default" .Values.serviceAccount.name }}
  {{- end }}
{{- end }}


{{/* * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * *
  *
  * Construct the path for publish-service
  * 
  */}}
{{- define "n42-gateway.controller.publishServicePath" -}}
  {{- if .Values.controller.publishService.pathOverride }}
    {{- .Values.controller.publishService.pathOverride | trimSuffix "-" }}
  {{- else }}
    {{- printf "%s/%s" "$(POD_NAMESPACE)" (include "n42-gateway.fullname" .) | trimSuffix "-" }}
  {{- end }}
{{- end }}


{{/* * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * *
  *
  * Controller name in Ingress and Gateway classes
  * 
  */}}
{{- define "n42-gateway.controller-name" -}}
  {{- if .Values.controller.fullControllerName }}
    {{- .Values.controller.fullControllerName }}
  {{- else }}
    {{- "" }}n42-gateway.github.io/controller{{ with .Values.controller.ingressClassResource.controllerClass }}/{{ . }}{{ end }}
  {{- end }}
{{- end }}


{{/* * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * *
  *
  * Controller args, shared by the controller and the webhook so both render the same configuration
  *
  */}}
{{- define "n42-gateway.controller.args" -}}
- --configmap={{ .Release.Namespace }}/{{ include "n42-gateway.fullname" . }}
- --ingress-class={{ .Values.controller.ingressClass }}
{{- if .Values.controller.haproxy.enabled }}
- --master-socket=/var/run/haproxy/master.sock
{{- end }}
- --sort-backends
{{- if .Values.controller.tcp }}
- --tcp-services-configmap={{ .Release.Namespace }}/{{ include "n42-gateway.fullname" . }}-tcp
{{- end }}
{{- if or .Values.defaultBackend.enabled .Values.controller.defaultBackendService }}
- --default-backend-service={{ if .Values.defaultBackend.enabled }}{{ .Release.Namespace }}/{{ include "n42-gateway.defaultBackend.fullname" . }}{{ else }}{{ .Values.controller.defaultBackendService }}{{ end }}
{{- end }}
{{- with .Values.controller.fullControllerName }}
- --full-controller-name={{ . }}
{{- else }}
  {{- with .Values.controller.ingressClassResource.controllerClass }}
- --controller-class={{ . }}
  {{- end }}
{{- end }}
{{- if and .Values.controller.publishService.enabled (not (hasKey .Values.controller.extraArgs "publish-service")) }}
- --publish-service={{ include "n42-gateway.controller.publishServicePath" . }}
{{- end }}
{{- range $key, $value := .Values.controller.extraArgs }}
  {{- if $value }}
- --{{ $key }}={{ $value }}
  {{- else }}
- --{{ $key }}
  {{- end }}
{{- end }}
{{- end }}


{{/* * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * * *
  *
  * Admission webhook
  *
  * The base is cut at 55 chars so the 63 chars limit never cuts "-webhook".
  *
  */}}
{{- define "n42-gateway.webhook.name" -}}
  {{- printf "%s-webhook" (include "n42-gateway.name" . | trunc 55 | trimSuffix "-") }}
{{- end }}

{{- define "n42-gateway.webhook.fullname" -}}
  {{- printf "%s-webhook" (include "n42-gateway.fullname" . | trunc 55 | trimSuffix "-") }}
{{- end }}

{{/* a different name label: the controller Service and Deployment must never select webhook pods */}}
{{- define "n42-gateway.webhook.selectorLabels" -}}
app.kubernetes.io/name: {{ include "n42-gateway.webhook.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{- define "n42-gateway.webhook.labels" -}}
helm.sh/chart: {{ include "n42-gateway.chart" . }}
{{ include "n42-gateway.webhook.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{- define "n42-gateway.webhook.serviceAccountName" -}}
  {{- include "n42-gateway.webhook.fullname" . }}
{{- end }}

{{- define "n42-gateway.webhook.tlsSecretName" -}}
  {{- printf "%s-tls" (include "n42-gateway.webhook.fullname" .) }}
{{- end }}

{{/* haproxy -c must run with the same HAProxy version that serves traffic */}}
{{- define "n42-gateway.webhook.checkerImageMap" -}}
  {{- $img := .Values.controller.image }}
  {{- if .Values.webhook.checker.image }}
    {{- $img = .Values.webhook.checker.image }}
    {{- if not (and $img.registry $img.repository $img.tag) }}
      {{- fail "webhook.checker.image must have registry, repository and tag" }}
    {{- end }}
  {{- else if .Values.controller.haproxy.enabled }}
    {{- $img = .Values.controller.haproxy.image }}
  {{- end }}
  {{- /* a numeric tag must keep its form on the way through YAML */ -}}
  {{- toYaml (merge (dict "tag" (toString $img.tag)) $img) }}
{{- end }}

{{- define "n42-gateway.webhook.checkerImage" -}}
  {{- $img := include "n42-gateway.webhook.checkerImageMap" . | fromYaml }}
  {{- printf "%v/%v:%v" $img.registry $img.repository $img.tag }}
{{- end }}

{{- define "n42-gateway.webhook.checkerImagePullPolicy" -}}
  {{- default "" (include "n42-gateway.webhook.checkerImageMap" . | fromYaml).pullPolicy }}
{{- end }}

{{- define "n42-gateway.webhook.validate" -}}
  {{- /* older API servers drop the match conditions and have no ValidatingAdmissionPolicy */ -}}
  {{- if not (semverCompare ">= 1.30-0" .Capabilities.KubeVersion.Version) }}
    {{- fail (printf "webhook.enabled needs Kubernetes 1.30 or newer, found %s" .Capabilities.KubeVersion.Version) }}
  {{- end }}
  {{- if not (has .Values.webhook.failurePolicy (list "Ignore" "Fail")) }}
    {{- fail (printf "webhook.failurePolicy must be Ignore or Fail, found %v" .Values.webhook.failurePolicy) }}
  {{- end }}
  {{- $t := int .Values.webhook.timeoutSeconds }}
  {{- if ne (toString $t) (toString .Values.webhook.timeoutSeconds) }}
    {{- fail (printf "webhook.timeoutSeconds must be a whole number, found %v" .Values.webhook.timeoutSeconds) }}
  {{- end }}
  {{- if or (lt $t 1) (gt $t 30) }}
    {{- fail (printf "webhook.timeoutSeconds must be between 1 and 30, found %v" .Values.webhook.timeoutSeconds) }}
  {{- end }}
  {{- $p := int .Values.webhook.port }}
  {{- if ne (toString $p) (toString .Values.webhook.port) }}
    {{- fail (printf "webhook.port must be a whole number, found %v" .Values.webhook.port) }}
  {{- end }}
  {{- if or (lt $p 1) (gt $p 65535) }}
    {{- fail (printf "webhook.port must be between 1 and 65535, found %v" .Values.webhook.port) }}
  {{- end }}
  {{- if not (has .Values.webhook.certificate.mode (list "self-managed" "cert-manager")) }}
    {{- fail (printf "webhook.certificate.mode must be self-managed or cert-manager, found %v" .Values.webhook.certificate.mode) }}
  {{- end }}
  {{- /* with equal names the controller or default backend Service would select webhook pods */ -}}
  {{- $name := include "n42-gateway.webhook.name" . }}
  {{- if eq $name (include "n42-gateway.name" .) }}
    {{- fail (printf "the webhook name label %s is also the name label of the controller, change nameOverride" $name) }}
  {{- end }}
  {{- $fullname := include "n42-gateway.webhook.fullname" . }}
  {{- if eq $fullname (include "n42-gateway.fullname" .) }}
    {{- fail (printf "the webhook name %s is also the name of the controller, change fullnameOverride" $fullname) }}
  {{- end }}
  {{- if .Values.defaultBackend.enabled }}
    {{- if eq $name (include "n42-gateway.defaultBackend.name" .) }}
      {{- fail (printf "the webhook name label %s is also the name label of the default backend, change nameOverride or defaultBackend.name" $name) }}
    {{- end }}
    {{- if eq $fullname (include "n42-gateway.defaultBackend.fullname" .) }}
      {{- fail (printf "the webhook name %s is also the name of the default backend, change defaultBackend.name" $fullname) }}
    {{- end }}
  {{- end }}
{{- end }}
