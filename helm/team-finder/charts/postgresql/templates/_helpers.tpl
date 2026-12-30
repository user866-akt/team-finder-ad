{{- define "team-finder.postgresql.fullname" -}}
{{- $global := .Values.global | default dict -}}
{{- $database := $global.database | default dict -}}
{{- default (.Values.fullnameOverride | default (printf "%s-%s" .Release.Name .Chart.Name)) $database.host | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "team-finder.postgresql.secretName" -}}
{{- $global := .Values.global | default dict -}}
{{- $database := $global.database | default dict -}}
{{- default (.Values.auth.secretName | default (include "team-finder.postgresql.fullname" .)) $database.secretName -}}
{{- end -}}

{{- define "team-finder.postgresql.selectorLabels" -}}
app.kubernetes.io/name: {{ .Chart.Name }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end -}}

{{- define "team-finder.postgresql.labels" -}}
{{ include "team-finder.postgresql.selectorLabels" . }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end -}}
