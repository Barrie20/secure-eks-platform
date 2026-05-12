{{/*
Common labels applied to every resource.
*/}}
{{- define "sample-api.labels" -}}
app.kubernetes.io/name: {{ .Chart.Name }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
helm.sh/chart: {{ .Chart.Name }}-{{ .Chart.Version }}
{{- end }}

{{/*
Selector labels (subset of labels used in matchLabels).
*/}}
{{- define "sample-api.selectorLabels" -}}
app.kubernetes.io/name: {{ .Chart.Name }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Full name: release-chart.
*/}}
{{- define "sample-api.fullname" -}}
{{ .Release.Name }}-{{ .Chart.Name }}
{{- end }}
