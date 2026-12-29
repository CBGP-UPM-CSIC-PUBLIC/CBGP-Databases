require 'dotenv/load'

# Load .env file in development; in production, rely on Docker Compose env vars
Dotenv.load unless ENV['RACK_ENV'] == 'production'

# Set default values if not provided by .env or Docker Compose
ENV['VIRTUOSO_HOST'] ||= 'localhost:8890'

# Validate required environment variables
abort 'Missing NOTIFY_PW in environment variables or .env file' unless ENV['NOTIFY_PW']
abort 'Missing CBGP_USERS in environment variables or .env file' unless ENV['CBGP_USERS']
abort 'Missing CBGP_SECRET in environment variables or .env file' unless ENV['CBGP_SECRET']
abort 'Missing NOTIFY_UN in environment variables or .env file' unless ENV['NOTIFY_UN']

# Parse and assign environment variables
USERS = JSON.parse(ENV.fetch('CBGP_USERS', nil))
CBGP_SECRET = ENV.fetch('CBGP_SECRET', nil)
# NOTIFY_TO used to receive every user-facing submission on a form with no
# trigger. Every email is now an ontology trigger, addressed through
# TRIGGER_RECIPIENTS, so a NOTIFY_TO left in an older .env is ignored: say so.
unless ENV['NOTIFY_TO'].to_s.strip.empty?
  warn 'NOTIFY_TO is no longer used and is ignored. Every email is now an ontology trigger: put its ' \
       'addresses in TRIGGER_RECIPIENTS, under the key the trigger names (local:trigger-recipient-key).'
end
NOTIFY_UN = ENV.fetch('NOTIFY_UN', nil)
NOTIFY_PW = ENV.fetch('NOTIFY_PW', nil)
# Outgoing mail account/server for admin notifications (e.g. new User
# submissions). Currently standing in with Mark's company mailer until the
# institute issues a dedicated account for this — swap via .env when it
# arrives, no code changes needed. Defaults below match that stand-in account.
NOTIFY_FROM = ENV.fetch('NOTIFY_FROM', 'mark.wilkinson@upm.es')
NOTIFY_SMTP_ADDRESS = ENV.fetch('NOTIFY_SMTP_ADDRESS', 'mail.fairdata.systems')
NOTIFY_SMTP_PORT = ENV.fetch('NOTIFY_SMTP_PORT', '587')
NOTIFY_SMTP_STARTTLS = ENV.fetch('NOTIFY_SMTP_STARTTLS', 'true') == 'true'
NOTIFY_SMTP_AUTH = ENV.fetch('NOTIFY_SMTP_AUTH', 'login') # :plain, :login, :cram_md5, or "none" for no auth
# Virtuoso, not GraphDB, as of 2026-08-25 (see CHANGELOG) - GraphDB's licensing
# requiring periodic re-registration even for the free tier was the trigger;
# Virtuoso Open Source has no such requirement.
#
# Unlike GraphDB, which hosts multiple named "repositories" inside one server
# process, a single Virtuoso process is one quad store. To keep the SCD Type
# 2 history store (see lib/queries.rb delete_dataset_query) *physically*
# separate from the current-state store - so current-state queries can never
# accidentally match a history graph, the same reasoning as before - this
# project runs two separate Virtuoso containers/processes, one per store,
# rather than one Virtuoso instance with the two separated by named graph
# alone. VIRTUOSO_HOST/VIRTUOSO_HISTORY_HOST are therefore two different
# host:port pairs, not a shared host with two dbnames.
VIRTUOSO_HOST = ENV.fetch('VIRTUOSO_HOST', nil)
VIRTUOSO_USER = ENV.fetch('VIRTUOSO_USER', nil)
VIRTUOSO_PASS = ENV.fetch('VIRTUOSO_PASS', nil)
VIRTUOSO_HISTORY_HOST = ENV.fetch('VIRTUOSO_HISTORY_HOST', nil)
HISTORY_USER = ENV.fetch('HISTORY_USER', VIRTUOSO_USER)
HISTORY_PASS = ENV.fetch('HISTORY_PASS', VIRTUOSO_PASS)
CBGP_KB = ENV.fetch('CBGP_KB', 'https://w3id.org/CBGP-App')

# The two names every stored record is built on. They are the ONLY place the
# code names an institution's namespaces: every form, field and answer is
# ONTOLOGY_NAMESPACE + its class name, and every record's graph is BASE_URI +
# dbname + "/context/" + id. The defaults are this deployment's (CBGP's)
# values. Set them once, before any data is loaded: changing either on an
# existing store leaves its data under the old names (migrate it first, e.g.
# with utilities/export_store_csv.rb and load_store_csv.rb).
ONTOLOGY_NAMESPACE = ENV.fetch('ONTOLOGY_NAMESPACE', 'https://w3id.org/CBGP-App#')
BASE_URI = ENV.fetch('GRAPH_BASE_URI', 'http://admin.cbgp.upm.es/graphs/datasets/')
# Class names are read as the part after '#', so the namespace must end in one.
abort "ONTOLOGY_NAMESPACE must be an http(s) IRI ending in '#' (got #{ONTOLOGY_NAMESPACE.inspect})" unless ONTOLOGY_NAMESPACE.match?(%r{\Ahttps?://[^\s<>"#]+#\z})
abort "GRAPH_BASE_URI must be an http(s) IRI ending in '/' (got #{BASE_URI.inspect})" unless BASE_URI.match?(%r{\Ahttps?://[^\s<>"#]+/\z})

# Put in front of every trigger email's subject (e.g. "[CBGP]"); empty for none.
EMAIL_SUBJECT_PREFIX = ENV.fetch('EMAIL_SUBJECT_PREFIX', '[CBGP]').strip

# Symbolic-key => real-address map for ontology-driven activity triggers
# (local:has-triggers, see lib/triggers.rb). The ontology only ever
# declares a symbolic local:trigger-recipient-key (e.g.
# "photo_id_scheduler") - never a literal address, since the ontology is
# synced publicly (w3id.org/GitHub Pages). Optional: a trigger whose key
# isn't listed here simply fails (logged via warn, not fatal - see
# CBGP::Triggers.dispatch), so this is not in the required-env abort list
# above.
# A key's value is one address, a comma-separated list ("a@x.org, b@x.org"),
# or a JSON array (["a@x.org", "b@x.org"]); each becomes a list of addresses.
TRIGGER_RECIPIENTS = JSON.parse(ENV.fetch('TRIGGER_RECIPIENTS', '{}')).transform_values do |v|
  Array(v).flat_map { |a| a.to_s.split(',') }.map { |a| a.strip.delete('\'"') }.reject(&:empty?)
end

# The app's own externally-reachable URL, for "open this record" links in
# trigger emails (lib/triggers.rb's EmailTrigger). Deliberately separate
# from BASE_URI above, which is the RDF graph namespace, not a clickable
# web address - EmailTrigger has no live Sinatra request to derive one from.
APP_BASE_URL = ENV.fetch('APP_BASE_URL', 'http://localhost:4567')

# The folder holding the printable-document templates (lib/documents.rb):
# the approved .pdf files of the private CBGP-Paper-Forms repository, copied
# there by hand. The ontology names only each template's FILE NAME, never a
# folder. Optional: without it, a document's button says the template is not
# available. docker-compose.yml sets it to /templates (the paper-forms mount).
DOCUMENT_TEMPLATES_DIR = ENV.fetch('DOCUMENT_TEMPLATES_DIR', '').strip

# The Python that runs lib/fill_pdf.py (it needs pypdf and reportlab). The
# Docker image has them in the system python3; set this only to use another
# one, e.g. a virtualenv when running the app outside Docker.
DOCUMENT_PYTHON = ENV.fetch('DOCUMENT_PYTHON', 'python3').strip

# Who is emailed when something goes wrong (lib/failure_alerts.rb): an error
# in a page, a notification that could not be sent, a failed nightly backup.
# A comma-separated list. Optional, but without it failures are only logged.
if ENV['FAILURE_ALERT_TO'].to_s.strip.empty?
  warn 'FAILURE_ALERT_TO is not set: failures (page errors, unsent notifications) will only be logged, ' \
       'not emailed. See docs/source/configuration.md.'
end

warn USERS
