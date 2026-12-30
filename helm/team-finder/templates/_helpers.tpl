{{- define "team-finder.issuerName" -}}
{{- default (printf "%s-selfsigned" .Release.Name) .Values.ingress.tls.issuer.name | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "team-finder.selectorLabels" -}}
app.kubernetes.io/name: {{ .Chart.Name }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end -}}

{{- define "team-finder.labels" -}}
{{ include "team-finder.selectorLabels" . }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end -}}

{{- define "team-finder.ingressServiceName" -}}
{{- $name := default (printf "%s-%s" .Release.Name .Chart.Name) .Values.fullnameOverride -}}
{{- if eq .Chart.Name "backend" -}}
  {{- $name = default $name .Values.global.backendService.name -}}
{{- end -}}
{{- $name | trunc 63 | trimSuffix "-" -}}
{{- end -}}
