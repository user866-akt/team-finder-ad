{{- define "team-finder.backend.fullname" -}}
{{- default (printf "%s-%s" .Release.Name .Chart.Name) .Values.fullnameOverride | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "team-finder.backend.serviceName" -}}
{{- $global := .Values.global | default dict -}}
{{- $backendService := $global.backendService | default dict -}}
{{- default (include "team-finder.backend.fullname" .) $backendService.name -}}
{{- end -}}

{{- define "team-finder.backend.servicePort" -}}
{{- $global := .Values.global | default dict -}}
{{- $backendService := $global.backendService | default dict -}}
{{- default .Values.service.port $backendService.port -}}
{{- end -}}

{{- define "team-finder.backend.secretName" -}}
{{- default (include "team-finder.backend.fullname" .) .Values.secret.existingSecret -}}
{{- end -}}

{{- define "team-finder.backend.selectorLabels" -}}
app.kubernetes.io/name: {{ .Chart.Name }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end -}}

{{- define "team-finder.backend.labels" -}}
{{ include "team-finder.backend.selectorLabels" . }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end -}}
