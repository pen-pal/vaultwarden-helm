{{- define "vaultwarden.name" -}}
{{- /* Keep the workload identity stable across Helm package names. */ -}}
{{- default "vaultwarden" .Values.nameOverride | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "vaultwarden.fullname" -}}
{{- $name := include "vaultwarden.name" . -}}
{{- if .Values.fullnameOverride -}}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" -}}
{{- else if contains $name .Release.Name -}}
{{- .Release.Name | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" -}}
{{- end -}}
{{- end -}}

{{- define "vaultwarden.selectorLabels" -}}
app.kubernetes.io/name: {{ include "vaultwarden.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end -}}

{{- define "vaultwarden.labels" -}}
{{- $standard := include "vaultwarden.selectorLabels" . | fromYaml -}}
{{- $_ := set $standard "helm.sh/chart" (printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-") -}}
{{- $_ := set $standard "app.kubernetes.io/version" .Chart.AppVersion -}}
{{- $_ := set $standard "app.kubernetes.io/managed-by" .Release.Service -}}
{{- toYaml (merge $standard .Values.commonLabels) -}}
{{- end -}}

{{- define "vaultwarden.serviceAccountName" -}}
{{- if .Values.serviceAccount.create -}}
{{- default (include "vaultwarden.fullname" .) .Values.serviceAccount.name -}}
{{- else -}}
{{- default "default" .Values.serviceAccount.name -}}
{{- end -}}
{{- end -}}

{{- define "vaultwarden.claimName" -}}
{{- default (include "vaultwarden.fullname" .) .Values.persistence.existingClaim -}}
{{- end -}}

{{- define "vaultwarden.host" -}}
{{- $domain := required "vaultwarden.domain is required" .Values.vaultwarden.domain -}}
{{- $url := urlParse $domain -}}
{{- if and (or .Values.ingress.enabled .Values.httpRoute.enabled) (ne $url.scheme "https") -}}
{{- fail "vaultwarden.domain must be an HTTPS origin when ingress or httpRoute is enabled" -}}
{{- end -}}
{{- $url.hostname -}}
{{- end -}}

{{- define "vaultwarden.environment" -}}
{{- $settings := .Values.vaultwarden -}}
{{- $db := .Values.database -}}
{{- $smtp := .Values.smtp -}}
{{- $env := dict
      "DOMAIN" $settings.domain
      "ROCKET_ADDRESS" $settings.bindAddress
      "ROCKET_PORT" .Values.service.targetPort
      "DATA_FOLDER" "/data"
      "SIGNUPS_ALLOWED" $settings.signupsAllowed
      "INVITATIONS_ALLOWED" $settings.invitationsAllowed
      "WEB_VAULT_ENABLED" $settings.webVaultEnabled -}}
{{- $secrets := dict -}}
{{- if eq $db.type "sqlite" -}}
  {{- $_ := set $env "DATABASE_URL" "sqlite:///data/db.sqlite3" -}}
{{- else -}}
  {{- $_ := set $secrets "DATABASE_URL" (dict "name" (required "database.existingSecret is required for PostgreSQL or MySQL" $db.existingSecret) "key" $db.key) -}}
{{- end -}}
{{- with $settings.adminToken.existingSecret -}}
  {{- $_ := set $secrets "ADMIN_TOKEN" (dict "name" . "key" $settings.adminToken.key) -}}
{{- end -}}
{{- if $smtp.enabled -}}
  {{- $_ := set $env "SMTP_HOST" (required "smtp.host is required when SMTP is enabled" $smtp.host) -}}
  {{- $_ := set $env "SMTP_FROM" (required "smtp.from is required when SMTP is enabled" $smtp.from) -}}
  {{- $_ := set $env "SMTP_SECURITY" $smtp.security -}}
  {{- with $smtp.port -}}{{- $_ := set $env "SMTP_PORT" . -}}{{- end -}}
  {{- with $smtp.existingSecret -}}
    {{- $_ := set $secrets "SMTP_USERNAME" (dict "name" . "key" $smtp.usernameKey) -}}
    {{- $_ := set $secrets "SMTP_PASSWORD" (dict "name" . "key" $smtp.passwordKey) -}}
  {{- end -}}
{{- end -}}
{{- $items := list -}}
{{- range $key, $val := $env -}}
  {{- $items = append $items (dict "name" $key "value" (toString $val)) -}}
{{- end -}}
{{- range $key, $ref := $secrets -}}
  {{- $items = append $items (dict "name" $key "valueFrom" (dict "secretKeyRef" $ref)) -}}
{{- end -}}
{{- $seen := merge (deepCopy $env) $secrets -}}
{{- range $key, $val := .Values.env -}}
  {{- if hasKey $seen $key -}}{{- fail (printf "env.%s overlaps a chart-managed variable" $key) -}}{{- end -}}
  {{- $_ := set $seen $key true -}}
  {{- $items = append $items (dict "name" $key "value" (toString $val)) -}}
{{- end -}}
{{- range .Values.extraEnv -}}
  {{- if hasKey $seen .name -}}{{- fail (printf "extraEnv variable %s is already configured" .name) -}}{{- end -}}
  {{- $_ := set $seen .name true -}}
  {{- $items = append $items . -}}
{{- end -}}
{{- toYaml $items -}}
{{- end -}}
