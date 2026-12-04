require "cgi"
require "json"
require "yaml"

def escape(value)
  CGI.escapeHTML(value.to_s)
end

def snippet(id, code)
  <<~HTML
    <div class="snippet">
      <button type="button" data-copy="#{escape(id)}" hidden>Copy</button>
      <pre id="#{escape(id)}"><code>#{escape(code.rstrip)}</code></pre>
    </div>
  HTML
end

def example_cards(chart, examples)
  examples.map do |example|
    file = example.fetch("file")
    id = file.delete_suffix(".values.yaml")
    content = File.read(File.join(chart, "examples", file))
    <<~HTML
      <article id="example-#{escape(id)}" class="example">
        <h3>#{escape(example.fetch("title"))}</h3>
        <p>#{escape(example.fetch("description"))}</p>
        <dl class="example-details">
          <dt>Prerequisites</dt><dd>#{escape(example.fetch("prerequisites"))}</dd>
          <dt>What to change</dt><dd>#{escape(example.fetch("changes"))}</dd>
        </dl>
        <a href="examples/#{escape(file)}" download>Download #{escape(file)}</a>
        <details>
          <summary>View values</summary>
          #{snippet("values-#{id}", content)}
        </details>
      </article>
    HTML
  end.join
end

def setting_type(field, schema)
  if field.key?("$ref")
    return setting_type(schema.dig(*field.fetch("$ref").delete_prefix("#/").split("/")), schema)
  end
  if field.key?("enum")
    return field.fetch("enum").map { |item| JSON.generate(item) }.join(" / ")
  end
  if field.key?("anyOf")
    return field.fetch("anyOf").map { |item| setting_type(item, schema) }.join(" / ")
  end

  Array(field.fetch("type")).join(" / ")
end

def setting_rows(properties, values, schema, prefix = nil)
  properties.flat_map do |name, field|
    key = [prefix, name].compact.join(".")
    value = values.fetch(name)
    if field.key?("properties")
      setting_rows(field.fetch("properties"), value, schema, key)
    else
      <<~HTML
        <tr><th scope="row"><code>#{escape(key)}</code></th><td><code>#{escape(JSON.generate(value))}</code></td>
        <td>#{escape(setting_type(field, schema))}</td><td>#{escape(field.fetch("description"))}</td></tr>
      HTML
    end
  end
end

GROUPS = {
  "Application and image" => %w[nameOverride fullnameOverride commonLabels replicaCount image imagePullSecrets],
  "Vaultwarden and credentials" => %w[vaultwarden database smtp env extraEnv envFrom],
  "Storage" => %w[persistence extraVolumes extraVolumeMounts],
  "Service and routing" => %w[service ingress httpRoute networkPolicy],
  "Pod identity and scheduling" => %w[serviceAccount resources podSecurityContext securityContext podAnnotations podLabels nodeSelector tolerations affinity priorityClassName terminationGracePeriodSeconds],
  "Health checks" => %w[startupProbe readinessProbe livenessProbe tests]
}.freeze

def values_reference(chart)
  schema = JSON.parse(File.read(File.join(chart, "values.schema.json")))
  values = YAML.safe_load_file(File.join(chart, "values.yaml"))
  properties = schema.fetch("properties")
  GROUPS.merge("Other settings" => properties.keys - GROUPS.values.flatten).filter_map.with_index do |(title, keys), index|
    next if keys.empty?

    rows = setting_rows(properties.slice(*keys), values, schema).join
    <<~HTML
      <section id="settings-#{index}" class="value-group" data-value-group>
        <h2>#{escape(title)}</h2>
        <div class="table-scroll" role="region" aria-label="#{escape(title)}" tabindex="0">
          <table>
            <thead><tr><th scope="col">Key</th><th scope="col">Default</th><th scope="col">Type or options</th><th scope="col">Description</th></tr></thead>
            <tbody>#{rows}</tbody>
          </table>
        </div>
      </section>
    HTML
  end.join
end

source, chart, output, repository_url, chart_name, chart_version, app_version = ARGV
replacements = {
  "__REPOSITORY_URL__" => escape(repository_url),
  "__CHART_NAME__" => escape(chart_name),
  "__CHART_VERSION__" => escape(chart_version),
  "__APP_VERSION__" => escape(app_version),
  "__EXAMPLES__" => example_cards(chart, JSON.parse(File.read(File.join(source, "examples.json")))),
  "__VALUES_REFERENCE__" => values_reference(chart)
}

%w[index.html values.html].each do |page|
  template = File.read(File.join(source, page))
  File.write(File.join(output, page), template.gsub(Regexp.union(replacements.keys)) { |token| replacements.fetch(token) })
end
