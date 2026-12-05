require "open3"
require "yaml"

CHART = File.expand_path("..", __dir__)

def render(version, *args, error: nil)
  yaml, stderr, status = Open3.capture3("helm", "template", "vaultwarden", CHART, "--kube-version", version, *args)
  if error
    raise "Expected #{error}, received #{stderr}" if status.success? || !stderr.include?(error)
    return []
  end
  raise stderr unless status.success?
  YAML.load_stream(yaml)
end

def assert(condition, explanation)
  raise explanation unless condition
end

def verify_pod(resources)
  deployment = resources.find { |doc| doc["kind"] == "Deployment" }.fetch("spec")
  pod = deployment.dig("template", "spec")
  container = pod.fetch("containers").first
  port = container.dig("ports", 0, "containerPort")
  env = container.fetch("env").to_h { |entry| [entry.fetch("name"), entry] }
  service = resources.find { |doc| doc["kind"] == "Service" }
  selector = deployment.dig("selector", "matchLabels")
  assert(deployment.dig("strategy", "type") == "Recreate", "Vaultwarden must use Recreate")
  assert(selector["app.kubernetes.io/name"] == "vaultwarden", "Workload name changed with the package name")
  assert(service.dig("spec", "selector") == selector, "Service selector differs from Deployment")
  assert(selector.all? { |key, value| deployment.dig("template", "metadata", "labels", key) == value }, "Pod does not match selector")
  assert(port.to_s == env.dig("ROCKET_PORT", "value"), "Rocket and container ports differ")
  assert(pod["automountServiceAccountToken"] == false, "Unexpected service-account token")
  assert(container.dig("securityContext", "readOnlyRootFilesystem") == true, "Root filesystem is writable")
  env
end

chart = YAML.safe_load_file(File.join(CHART, "Chart.yaml"))
values = YAML.safe_load_file(File.join(CHART, "values.yaml"))
listed = YAML.safe_load(chart.dig("annotations", "artifacthub.io/images")).map { |entry| entry.fetch("image") }
expected = ["#{values.dig("image", "repository")}:#{chart.fetch("appVersion")}-alpine", values.dig("tests", "image")]
assert(listed == expected, "artifacthub.io/images #{listed} must match #{expected}")

%w[1.35.11 1.36.7 1.37.3].each do |version|
  documents = []
  default = render(version)
  env = verify_pod(default)
  claim = default.find { |doc| doc["kind"] == "PersistentVolumeClaim" }
  assert(claim.dig("metadata", "annotations", "helm.sh/resource-policy") == "keep", "PVC retention lost")
  default_names = default.select { |doc| %w[Deployment Service PersistentVolumeClaim ServiceAccount].include?(doc["kind"]) }
  assert(default_names.all? { |doc| doc.dig("metadata", "name") == "vaultwarden" }, "Default resource name changed with the package name")
  assert(!claim.fetch("spec").key?("storageClassName"), "Default must use the cluster StorageClass")
  assert(env.dig("SIGNUPS_ALLOWED", "value") == "false", "Signups enabled by default")
  assert(env.dig("DATABASE_URL", "value") == "sqlite:///data/db.sqlite3", "Wrong SQLite path")
  assert(!env.key?("ADMIN_TOKEN"), "Unexpected admin authentication")
  documents.concat(default)

  Dir.glob(File.join(CHART, "examples", "*.values.yaml")).each do |file|
    examples = render(version, "-f", file)
    env = verify_pod(examples)
    if file.include?("postgresql")
      %w[DATABASE_URL ADMIN_TOKEN SMTP_USERNAME SMTP_PASSWORD].each do |name|
        assert(env.dig(name, "valueFrom", "secretKeyRef", "name"), "#{name} must come from a Secret")
      end
      assert(examples.none? { |doc| doc["kind"] == "PersistentVolumeClaim" }, "Existing claim was replaced")
    end
    documents.concat(examples)
  end

  ephemeral = render(version, "--set", "persistence.enabled=false,replicaCount=0,serviceAccount.create=false")
  assert(ephemeral.none? { |doc| %w[PersistentVolumeClaim ServiceAccount Pod].include?(doc["kind"]) }, "Disabled features created resources")
  documents.concat(ephemeral)
  static = render(version, "--set-string", "persistence.storageClass=")
  assert(static.find { |doc| doc["kind"] == "PersistentVolumeClaim" }.dig("spec", "storageClassName") == "", "Explicit no-storage-class setting lost")
  documents.concat(static)
  documents.concat(render(version, "--set", "database.type=mysql,database.existingSecret=db,service.type=NodePort,service.nodePort=31080"))
  document = render(version, "--set", "service.targetPort=9090,vaultwarden.bindAddress=::", "--set-json", "livenessProbe=null")
  deployment = document.find { |doc| doc["kind"] == "Deployment" }
  assert(!deployment.dig("spec", "template", "spec", "containers", 0).key?("livenessProbe"), "Null probe remained enabled")
  assert(verify_pod(document).dig("ROCKET_ADDRESS", "value") == "::", "IPv6 bind address was lost")
  documents.concat(document)

sidecar = render(version, "-f", File.join(CHART, "examples", "litestream.values.yaml"))
init = sidecar.find { |doc| doc["kind"] == "Deployment" }.dig("spec", "template", "spec", "initContainers")
assert(init.map { |c| [c["name"], c["restartPolicy"]] } == [["litestream-restore", nil], ["litestream", "Always"]], "Litestream restore and sidecar order changed")
assert(init.all? { |c| c["volumeMounts"].any? { |m| m["name"] == "data" } }, "Litestream must mount the data volume")

  policy = render(version, "-f", File.join(CHART, "examples", "restricted-network.values.yaml"),
    "--set", "database.type=postgresql,database.existingSecret=db,smtp.enabled=true,smtp.host=mail,smtp.from=a@b.c,smtp.security=force_tls")
  spec = policy.find { |doc| doc["kind"] == "NetworkPolicy" }.fetch("spec")
  egress_ports = spec.fetch("egress").flat_map { |rule| rule.fetch("ports").map { |port| port["port"] } }
  web = spec.fetch("egress").find { |rule| rule.key?("to") }
  assert(spec["policyTypes"] == %w[Ingress Egress], "Presets must restrict both directions")
  assert(egress_ports == [53, 53, 80, 443, 5432, 465], "Unexpected egress ports #{egress_ports}")
  assert(web.dig("to", 0, "ipBlock", "except").include?("169.254.0.0/16"), "Cloud metadata must stay blocked")
  assert(spec["ingress"].any? { |rule| rule.dig("from", 0, "podSelector", "matchLabels", "app.kubernetes.io/name") == "vaultwarden-test" }, "Helm test Pod blocked")
  documents.concat(policy)
  open_ingress = render(version, "--set", "networkPolicy.enabled=true,networkPolicy.egress.enabled=false")
  spec = open_ingress.find { |doc| doc["kind"] == "NetworkPolicy" }.fetch("spec")
  assert(spec["policyTypes"] == ["Ingress"] && !spec["ingress"][0].key?("from"), "Empty ingress.from must allow any source on http only")
  legacy = render(version, "--set-json", 'networkPolicy={"enabled":true,"spec":{"policyTypes":["Ingress"],"ingress":[]}}')
  assert(legacy.find { |doc| doc["kind"] == "NetworkPolicy" }.dig("spec", "ingress") == [], "A full spec must replace the presets")
  render(version, "--set-json", 'networkPolicy={"enabled":true,"spec":{"ingress":[]}}', error: "policyTypes is required")

  {
    "replicaCount=2" => "replicaCount",
    "database.type=postgresql" => "database.existingSecret is required",
    "persistence.enabled=false,persistence.existingClaim=old" => "persistence.existingClaim requires",
    "ingress.enabled=true" => "must be an HTTPS origin",
    "httpRoute.enabled=true,vaultwarden.domain=https://vault.example.com" => "httpRoute.parentRefs is required",
    "smtp.enabled=true" => "smtp.host is required",
    "env.ROCKET_PORT=80" => "overlaps a chart-managed variable",
    "service.nodePort=31080" => "nodePort requires"
  }.each { |values, error| render(version, "--set", values, error: error) }

  puts "#{version}: example renders, durability and security defaults, and rejection cases passed"
  next unless ARGV.include?("--schemas")

  input = documents.compact.map { |doc| YAML.dump(doc) }.uniq.join
  output, status = Open3.capture2e(
    "kubeconform", "-strict", "-summary", "-kubernetes-version", version,
    "-skip", "HTTPRoute", stdin_data: input
  )
  puts output
  abort "Schema validation failed on #{version}" unless status.success?
end
