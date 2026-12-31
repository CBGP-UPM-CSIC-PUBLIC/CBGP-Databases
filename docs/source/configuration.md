# Configuration

Once the two Virtuoso containers exist (see [Installation](installation.md)),
the application needs a `.env` file telling it how to reach them and a few
other things. Copy the template and fill it in:

```bash
cp .env.example .env
```

`.env` is deliberately excluded from version control (it holds real
passwords) — `.env.example` is the checked-in template with safe
placeholder values, always kept up to date with whatever the application
actually reads. If a setting described below doesn't appear in
`.env.example`, that's worth flagging — it means this page or the template
has drifted out of sync with the code.

The application refuses to start at all if a handful of these are missing
— that's deliberate, so a misconfigured instance fails immediately and
loudly on startup rather than serving a broken login page.

## Login accounts

```
CBGP_USERS={"someadmin":{"password":"change-me","role":"admin"},"someuser":{"password":"change-me","role":"user"}}
```

Every login this instance accepts, as a single-line JSON object. Each
entry's key is the username; `password` is checked as plain text against
whatever's typed into the login form (there's no separate user-management
screen — accounts are managed by editing this value and restarting);
`role` is either `"admin"` (full read/write access to every form) or
`"user"` (the public-facing submission forms described in the
[User Guide](user_guide.md), and nothing else: a user account cannot search,
read or change records, so it can be shared by everyone at the institute). Add as many accounts as needed, one entry per
person.

The application never writes the accounts or their passwords to its log.
Versions before this one printed them every time the application started: if
you keep logs from those versions, treat them as being as confidential as
`.env` itself, and consider changing the passwords.

```
CBGP_SECRET=change-me-to-a-long-random-string
```

A long, random, secret string used to cryptographically sign session
cookies — anyone who knows this value could forge a logged-in session, so
treat it the same as a password. Generate one with, e.g.:

```bash
ruby -rsecurerandom -e 'puts SecureRandom.hex(32)'
```

There's no way to "rotate" this without invalidating every currently
logged-in session (which is harmless — people just have to log in again),
so changing it is safe to do at any time.

## Ontology

```
CBGP_KB=https://w3id.org/CBGP-App
```

Where the application reads its ontology from — this is what makes the
whole system work the way described in [Philosophy & Design](philosophy.md):
every field, form, and label comes from here, read fresh over the network
each time the application needs it (or when an administrator triggers a
manual refresh). The public default shown above is correct for this
institute's normal deployment; there's no reason to change it unless
running a separate, private fork of the ontology for testing.

That includes the application's own interface text — hints inside boxes,
the captions of small buttons, the names of entries in the Query Data list —
each of which is a class in the ontology with a label per language, so it can
be reworded or translated by editing the ontology rather than the
application; see [Data Model](data_model.md#interface-text-lives-in-the-ontology).
After editing the ontology, the manual refresh mentioned above is what makes
a running application pick the change up.

### Ontology namespace and graph names

```
ONTOLOGY_NAMESPACE=https://w3id.org/CBGP-App#
GRAPH_BASE_URI=http://admin.cbgp.upm.es/graphs/datasets/
```

`ONTOLOGY_NAMESPACE` is the namespace of the ontology's forms, fields and
answers: the application reads every one of them as this namespace plus a
class name. `GRAPH_BASE_URI` is the start of the name of every record's graph
in the store (`GRAPH_BASE_URI` + dbname + `/context/` + the record key). The
values above are the defaults, this Centre's own; an institution with its own
ontology sets its namespace here, and nothing in the code needs to change. The
namespace must end in `#` and the graph base in `/`; the application refuses
to start otherwise.

**Set both once, before any data is loaded.** Every stored record is named
with them. Changing either on a store that already holds data leaves that data
under the old names, invisible to the application. To move existing data to
new names, export it first (`utilities/export_store_csv.rb`) and load it again
under the new settings (see [Backup & Migration](backup_and_migration.md)).

## Virtuoso connection

```
VIRTUOSO_HOST=localhost:18890
VIRTUOSO_USER=dba
VIRTUOSO_PASS=change-me
VIRTUOSO_HISTORY_HOST=localhost:18891
```

`VIRTUOSO_HOST`/`VIRTUOSO_HISTORY_HOST` are where each of the two Virtuoso
containers listens — `localhost:18890`/`localhost:18891` are correct when
running the application directly on the same machine as Virtuoso; running
via `docker compose` overrides both automatically to reach the
`virtuoso-current`/`virtuoso-history` containers by their service names
instead, so it's safe to leave these at the defaults even in a Docker
deployment (see [Installation](installation.md)'s note about this).

`VIRTUOSO_USER` is almost always `dba` — Virtuoso's built-in superuser;
this application doesn't currently provision a separate least-privilege
SPARQL role. `VIRTUOSO_PASS` is that account's password — set once, the
first time each Virtuoso container starts (see
[Installation](installation.md)); editing it in `.env` later doesn't
retroactively change a running container's actual password.

Two optional variables, `HISTORY_USER`/`HISTORY_PASS`, exist only for the
unusual case where the history store needs *different* credentials than
the current-state one — leave them unset (the normal case) and they
quietly reuse `VIRTUOSO_USER`/`VIRTUOSO_PASS`.

## Outgoing email

```
NOTIFY_FROM=cbgp-databases@example.org
NOTIFY_UN=change-me
NOTIFY_PW=change-me
NOTIFY_SMTP_ADDRESS=smtp.example.org
NOTIFY_SMTP_PORT=587
NOTIFY_SMTP_STARTTLS=true
NOTIFY_SMTP_AUTH=login
```

These are the settings of the mail server the application sends its email
through: ordinary outgoing-mail-server settings, whatever an institute's own
mail server (or mail-sending service) requires. Ask whoever manages that
system for the right values, the same as for any other application that
sends mail through it.

Who receives an email is not set here. Every email the application sends
is an ontology trigger, and each trigger's addresses are set in
`TRIGGER_RECIPIENTS` (next section). Earlier versions sent submissions on
a form without a trigger to a `NOTIFY_TO` address; that setting is no
longer used, and the application says so at startup if it is still set.

## Activity triggers

```
TRIGGER_RECIPIENTS={"new_member_reviewer":"reviewer@example.org","new_project_reviewer":"reviewer@example.org","photo_id_scheduler":["photos@example.org","office@example.org"]}
EMAIL_SUBJECT_PREFIX=[CBGP]
APP_BASE_URL=https://staff.admin.cbgp.upm.es
```

The ontology can declare that selecting a specific answer, or creating a
new record of a specific form, should send an email — see
`local:has-triggers` in the ontology documentation. At the time of writing
three triggers are in use:

- `new_member_reviewer` is emailed whenever a staff request (Alta, Cambio,
  Baja; see [User
  Guide](user_guide.md#telling-the-administrators-about-staff-joining-changing-or-leaving))
  is sent.
- `new_project_reviewer` is emailed whenever a member announces a project
  application (see [User Guide](user_guide.md#announcing-a-project-application)).
  The email lists what the member filled in.
- `photo_id_scheduler` is emailed whenever a member's status becomes
  **Active**, so that the person's ID-card photo can be arranged. The email
  lists the member's name, surname(s), research group and CBGP ID: a trigger
  names the fields its email lists with `local:trigger-includes-field`, so
  the list is changed in the ontology, not here. Saving a member who is
  already Active sends nothing; only the change of status does.

A trigger on *creating* a
record fires only for submissions from the User side, never when an
administrator adds a record. Ontology triggers only ever
reference a *symbolic* recipient key like these, never a literal
address — the ontology is synced
publicly (w3id.org, GitHub Pages), so no real person's email address can
live in it. `TRIGGER_RECIPIENTS` is where each key actually resolves to an
address, on this deployment only; it's a JSON object, kept on one line,
same convention as `CBGP_USERS`. A key can send to several people: give it a
list (`["a@example.org","b@example.org"]`) or a comma-separated string
(`"a@example.org, b@example.org"`). If an ontology trigger references a key
that isn't listed here, only that one trigger fails: the record is still
saved, the failure is logged and reported to `FAILURE_ALERT_TO` (see
[Failure alerts](#failure-alerts)), and nothing else is affected, the same
fail-safe pattern as a malformed `has-formulas`/`has-defaults` entry
elsewhere in the ontology.

**The email's wording.** A trigger can give its email a subject line in
each language (`local:trigger-subject` in the ontology), which may name the
form (`%{form}`) and fields the trigger lists (`%{member_name}`), filled in
when the email is sent. `EMAIL_SUBJECT_PREFIX` (default `[CBGP]`; empty for
none) goes in front of every subject. A trigger without a subject gets a
standard one ("Action needed: " and the form's name). The rest of the
email's text is interface text in the ontology too. The email is written in
the language of the person whose action sent it. Because the ontology is
public, **its trigger texts must never contain a person's name, email address
or other personal data**: use the placeholders, which are filled in only in
the email itself.

All these settings are optional. Without `TRIGGER_RECIPIENTS`, any ontology
trigger asking for a recipient key fails (logged and reported, no email
sent).
Without `APP_BASE_URL`, trigger emails' "open this record" links default to
`http://localhost:4567`, which is only correct for local development — set
it to this deployment's real external URL in production. The AI agent's
pictures need it too (see [AI agent access](#ai-agent-access-mcp)).

## Printable documents

```
DOCUMENT_TEMPLATES_DIR=/templates
```

A form can offer documents to print from its records, such as the Alta
sheet that a new member and their PI sign (see `local:has-documents` in the
[Data Model](data_model.md#printable-documents-has-documents)).
Each document is a **template**: a PDF with form boxes, made in LibreOffice
and kept in the private CBGP-Paper-Forms repository, whose README explains
how to make one. The ontology names only the template's file name;
`DOCUMENT_TEMPLATES_DIR` is the folder on this server where the application
looks for it. `docker-compose.yml` sets it to `/templates` and mounts the
`paper-forms` folder next to it there, read-only.

**Templates go live by hand.** Nothing copies them from the repository
automatically. When a new or changed template has been reviewed, someone
with access to the server copies its `.pdf` into `paper-forms/`. The
application reads the folder on every request, so there is no restart.
Until then, the document's link opens a page saying the template is not
available, naming the file.

**Checking a template.** The dashboard links to *Printable documents*, a
page listing every document the forms offer, whether its template is on
this server, and any box whose name matches no field of the form (such a
box prints empty). Look at it after copying a template.

The filling is done by `lib/fill_pdf.py`, which needs Python with the
`pypdf` and `reportlab` packages. The Docker image has them. To run the
application outside Docker, point `DOCUMENT_PYTHON` at a Python that has
them, for example a virtualenv:

```
DOCUMENT_PYTHON=/path/to/venv/bin/python
```

The printed values are drawn onto the page and the form boxes are removed,
so they cannot be edited afterwards. The application does not store the
PDFs it produces; the browser is told not to keep a copy either.

## Page branding

```
SITE_LOGO=theme/logo.png
SITE_FOOTER_FILE=theme/footer.html
SITE_DASHBOARD_LINKS_FILE=theme/dashboard-links.html
```

These optional settings give the pages an institution's own look:

- `SITE_LOGO` is the logo at the top of each page: an image file (`.jpg`,
  `.png`, `.gif`, `.webp` or `.svg`), or an `http(s)` address. It is shown
  200 pixels wide.
- `SITE_FOOTER_FILE` is an HTML file shown at the foot of every page, for
  example a copyright notice. **The login page shows it too**, so put
  nothing private in it.
- `SITE_DASHBOARD_LINKS_FILE` is an HTML file shown on the administrators'
  dashboard only, for links particular to this institution.

Paths are relative to the application folder. `docker-compose.yml` mounts
the `theme` folder there, so with Docker put the files in `theme/`, next to
`docker-compose.yml`. Start from `theme/footer.example.html` and
`theme/dashboard-links.example.html`. Each HTML file is a fragment (no
`<html>` or `<body>`) and goes into the page exactly as written, so only
people trusted with the server should be able to edit it.

The files are read on every request, so an edit needs no restart; changing
a setting in `.env` does. Without a setting, or if its file cannot be read
(logged once), the page shows the built-in logo or footer, and no extra
links.

## Failure alerts

```
FAILURE_ALERT_TO=it-team@example.org,someone@example.org
```

Who is emailed when something goes wrong, as a comma-separated list. The
application emails them when:

- a page fails with an error. The person using it sees a short page saying
  that something went wrong; the email gives the page, the account and where
  in the code it failed;
- the database (either Virtuoso store) does not answer, or answers with a
  server error. Some pages carry on with an empty list when the database
  fails (the dashboard's pending requests, for example), so this alert is
  often the only sign of it;
- a trigger's email could not be sent (for example, its recipient key is
  missing from `TRIGGER_RECIPIENTS`). The record itself was saved;
- a tool of the [AI agent access](#ai-agent-access-mcp) fails unexpectedly.

The nightly backup script and the check that the application is running
(see [Backup & Migration](backup_and_migration.md#scheduling-automatic-backups))
use the same list, so it is the one place that says who is told about
failures.

The same problem is emailed at most once an hour, and the next email says
how many times it happened in between: a database that is down for an hour
sends one email, not one per page. An alert never contains what was typed
into a form, or a page's search terms, since they can hold personal data. The
error message itself can quote a stored value, so send alerts only to people
who may see the data.

The alerts go through the same mail server as every other email, so a
problem with the mail server itself can only be logged. Without
`FAILURE_ALERT_TO`, failures are only logged, and the application says so at
startup.

## AI agent access (MCP)

```
MCP_TOKEN=change-me-to-a-long-random-string
```

The application can answer questions for an AI agent (anything that speaks the
Model Context Protocol, such as Hermes) at `POST /mcp`, read-only. It is **off
unless `MCP_TOKEN` is set**: with the setting missing or blank the endpoint refuses
every request, it never means "no password". An agent proves itself by sending
the same string as an `Authorization: Bearer <token>` header, instead of the
session login a person uses. Generate a value with
`ruby -rsecurerandom -e 'puts SecureRandom.hex(32)'`, and treat it like any other
secret on this page. Changing it needs the container to be recreated (see
[After changing `.env`](#after-changing-env)). The whole deployment is meant to
sit behind the institute's network barrier; the token is the backstop if that
barrier is ever misconfigured. See
[Asking questions through an AI agent](admin/ai_agent.md) for what an agent can do
and how to connect one.

### Where the agent's pictures are kept

```
MCP_IMAGE_DIR=/server/mcp-images
```

The timelines and charts the agent draws are saved as PNG files on this server,
and the agent gives the person a short link to each one:
`APP_BASE_URL` + `/mcp/images/<random code>.png`. A link keeps working after the
chat page is reloaded and after the application restarts, for **one year**; then
the picture is deleted (pictures can show personal data) and the link says so.
Anyone who has a link can open it without logging in: the random code is the key,
and the server is only reachable inside the institute's network. Without
`APP_BASE_URL` there is no address to link to, so the picture is only attached to
the chat, where some agents (Hermes among them) lose it on a page reload; the
application reports this as a failure.

`MCP_IMAGE_DIR` is optional. The default is the `mcp-images` folder of the
application, which `docker-compose.yml` mounts from the folder of the same name
next to it, so the pictures survive a new container. The application runs as
user 999 in the container, so create that folder once, owned by that user,
before the first `docker compose up` (otherwise Docker creates it owned by
root, nothing can be saved, and a failure alert says so):

```
sudo install -d -o 999 -g 999 mcp-images
```

Leave the folder out of backups unless you want the pictures back: they are
redrawn on request.

## Verbose SPARQL/debug logging

Set `CBGP_DEBUG_SPARQL=true` (any truthy string) to re-enable a large volume
of `warn`-based debug logging that is silent by default: full generated
SPARQL query text, raw result-set dumps, and internal field-cache tracing.
It's off by default because printing this on every query is expensive
enough to visibly slow down a bulk operation (e.g. loading many
publications by DOI at once) — turn it on only while actively debugging a
query-shape problem, not for routine operation.

## Development output and personal data

Outside production the application writes a lot of development output to its
log: what each form posted, which widget each field got, which DOI is being
fetched. Some of that is personal data (a DNI, a phone number, an address).
In production (`RACK_ENV=production`, which the Docker image sets) it is not
written at all, because a server's log is often kept longer, and read by more
people, than the data it describes. Errors, failure alerts and start-up
messages are always written.

Set `CBGP_DEBUG=true` to write the development output in production too,
while chasing a problem, and remove it afterwards; `CBGP_DEBUG=false` turns it
off in development.

## A note on security

Every password and secret on this page — login passwords inside
`CBGP_USERS`, `VIRTUOSO_PASS`, `NOTIFY_PW`, `CBGP_SECRET` — lives *only* as
an environment variable the application reads once at startup. There is no
user/password database inside the application itself: no table of
accounts, no password hashes, nothing stored in Virtuoso or anywhere else
the application controls. There's nothing there for someone to break into
and steal, because none of it is stored there in the first place.

`.env` is the *convenient* way to supply these values — a plain file that
gets read once at startup — not the *only* way, and not a requirement.
Nothing about the application needs these values to ever touch disk at
all: any mechanism that can set real process environment variables works
exactly as well — a hosting platform's own secrets manager, `docker run -e
VAR=value`, a CI/CD pipeline's secret injection, or systemd's
`Environment=`/`EnvironmentFile=`. If a deployment's security policy
prefers secrets are never written to a file, skip `.env` entirely and
inject the same variables through whatever mechanism that platform
normally uses for secrets — the application has no idea, and doesn't
care, which mechanism supplied them.

## After changing `.env`

The application only reads `.env` once, at startup — editing it while the
application is already running has no effect until it's restarted:

- Running natively: stop and re-run `ruby run.rb`.
- Running via `docker compose`: `docker compose up -d` again picks up a
  changed `.env` automatically (Docker Compose re-creates a container
  whose configuration changed).

Note that this is different from *ontology* changes, which the running
application picks up on the next `/cbgp/refresh` without needing a
restart at all — see [Philosophy & Design](philosophy.md).
