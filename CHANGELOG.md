# Changelog

All notable changes to this project are documented here. Format loosely follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

Entries up to and including 0.5.0 are reconstructed retroactively from git
history, since formal per-release versioning wasn't tracked from the start.
Only two versions (0.0.3 and 0.2.0) correspond to an explicit commit message;
the rest are grouped by theme/date as a best-effort mapping. From this point
forward, every release ships with a matching `VERSION` file bump and an entry
here.

## [Unreleased]

## [0.25.0] - 2026-12-31

The *Printable documents* page works again in the Docker image, and the logo, footer and dashboard
links can be set by each deployment.

### Added
- **Page branding from the deployment** (asked for by Mark Wilkinson): `SITE_LOGO` (an image file or
  a web address), `SITE_FOOTER_FILE` (HTML for the foot of every page) and
  `SITE_DASHBOARD_LINKS_FILE` (HTML for the administrators' dashboard only). See *Page branding* in
  the configuration page.

### Changed
- The dashboard's links to the XML lists (active members, emails) are no longer in the code, since
  they are particular to CBGP. **To keep them, copy `theme/dashboard-links.example.html` to
  `theme/dashboard-links.html` and set `SITE_DASHBOARD_LINKS_FILE`.** The lists' addresses are unchanged.

### Fixed
- The *Printable documents* page (linked from the dashboard) failed with an error in the Docker
  image. Its template had a line break between `case` and the first `when`, which plain ERB, used
  in the image, refuses; development and the tests used `erubi`, which accepts it. Found by Mark
  Wilkinson on the running server. The tests now render with plain ERB, as the image does, and
  every view is compiled in a test.
- The copyright notice is back (its absence was noticed by Mark Wilkinson): the dashboard had lost
  its footer, and on the other pages it was black on dark green.

## [0.24.0] - 2026-12-30

One vocabulary for identifiers and requests (breaking: run
`utilities/rename_request_vocabulary.rb` after upgrading, and reload the MCP server in Hermes), the
Baja sheet, a clearer Accept/Reject panel, and new Workflows and Glossary pages.

### Added
- **The Baja sheet, to be signed on paper.** The member page's **Print:** line now offers two
  sheets: *Alta sheet (for signature)* and *Baja sheet (for signature)* (ontology:
  `member_baja_sheet`, template `hoja_baja.pdf` in CBGP-Paper-Forms). The Baja sheet carries the
  member's name, surname(s), DNI/NIE/passport, post and dates, a space to write the reason for
  leaving by hand (it is in the Baja request, not in the member record), and the same two
  signatures. A sheet prints what is saved in the record, whatever its status: the end date appears
  once it is in the member record (accepting the Baja request copies it there, or it is entered by
  hand and saved). No engine change was needed: a new sheet is an ontology entry plus a template.

### Changed
- The Alta sheet (template version 2) no longer has the *Motivo* tick boxes (new hire / category
  change / group change) or the gender tick boxes: one sheet per process, and changes (*Cambios*)
  get no sheet for now, because Administration handles them directly, often with complex funding.
- A form's Print links are listed in label order, so they always appear in the same order.
- **Breaking (ontology): `local:numbers-field` is renamed `local:auto-increment-field`.** Mark
  Wilkinson asked what the old name meant and chose the new one ("numbers" is a verb there, easily
  read as a plural noun). Same meaning: on a form, the named field is filled in with the next whole
  number when a record is saved. This version reads only the new name, and the ontology carries
  only the new name, so an older image run against the current ontology stops numbering the CBGP
  ID: production must move to this version together with the ontology. `check_ontology.rb` checks
  the new name. The ontology also has plainer labels for the two Alta/Baja values set on accept, written
  by Mark, and the three member-request field groups are named alike at his request: the Alta
  group's identifier `user-member-fields` is now `memberrequest-alta-fields` (only the ontology
  refers to it), and the labels read *Member request fields (Alta / Baja / Cambio)*.
- **Breaking (ontology, MCP, export): one vocabulary for identifiers and requests.** Mark Wilkinson
  found the old names hard to follow ("apply" sounded like a button; "internal identifier", "target",
  "applied to" hid their meaning) and decided the terms one by one; they are in the new **Glossary**
  page of the documentation (English and Spanish) and are now used in the ontology, the code, the
  screens, the docs and the MCP tools:
  - *record key*: the system-generated UUID in a record's IRI (code: `record_key`, was `primary_id`;
    the stored node keeps its old name `#primary_id`, so no stored data changes for this);
  - *institute internal code*, *CBGP ID*, *external identifier*; `is-primary-id` keeps its name;
  - requests are **Accepted** or **Rejected** (was "applied"); the member record a request created or
    changed is the *changed record*; the values a request's acceptance writes are *values set on accept*.
  Ontology renames: `applies-to` → `changes-records-of`, `apply-may-create` →
  `accept-may-create-record`, `apply-sets-field`/`apply-sets-value` →
  `set-on-accept-field`/`set-on-accept-value`, `has-apply-settings` → `has-values-set-on-accept`,
  `request-target-field` → `request-changed-record-field`, class `apply-setting` →
  `value-set-on-accept`, `memberrequest_applied_to` → `memberrequest_changed_record`,
  `request_status_applied` → `request_status_accepted`, and the request panel's UI texts (buttons now
  read *Accept: change this Member record* / *Accept: create a new Member record*). The accept route
  is `POST /cbgp/requests/:form/:id/accept`. MCP: a record is `{form, record_key, label}` and
  `get_record`, `record_history` and `linked_records` take `record_key` (was `id`); reload the MCP
  server in Hermes. CSV export's first column is *Record key*. `check_ontology.rb` checks the new
  names. **Upgrade:** deploy this image together with the ontology, then run
  `utilities/rename_request_vocabulary.rb` (try `--dry-run` first) once, to rename the stored request
  status and changed-record values in both stores; it is safe to run again. Laura's answer on project
  codes (relayed by Mark) settled the identifier terms: for private projects the institute internal
  code equals the external code, and both are always entered by hand.
- Record pages, reported by Mark Wilkinson while testing: the request panel's *Accept* and *Reject*
  buttons sat in white boxes that overlapped the panel's text (they took the page's style for whole
  forms); the heading of a form showed its identifier (*Add/Edit Memberrequest_alta Entry*) and is
  now the form's label (*Staff: new hire (Alta)*); the buttons read *Save* / *Guardar* on the
  administration forms and *Submit* / *Enviar* on the members' forms (ontology `ui_form_save`,
  `ui_form_submit`), instead of English-only *Submit Memberrequest_alta Record*; and a category tree
  box is only as tall as what it shows, instead of a fixed 200 px.
- The request panel says what accepting does and where (wording approved by Mark Wilkinson, after
  he read the existing member named on the panel as a second copy of the request shown below it,
  under a different name): *This request's DNI/NIE/PAS is already on a Member record in the
  database:*, and beside the Accept button: *Accepting copies the values in the form below (this
  request) into that Member record* (or *into a new Member record*). **If you change anything in
  the form below, click Save before clicking Accept:** Accept uses the form as it was last saved,
  and unsaved changes are lost. *Reject* is on its own line. New ontology texts
  `ui_request_copies_into_existing`, `ui_request_copies_into_new`, `ui_request_last_saved`; staff
  requests guide updated (English and Spanish).
- The Member form no longer lists the new-request email trigger (`member_new_submission_trigger`):
  a form's own trigger fires only when a member submits that form, and Member records are only
  ever saved by administrators, so it could never send anything. The three request forms keep it.
  Spotted while drawing the workflow; removed at Mark Wilkinson's request.
- Dashboard and printable-documents page legibility (requested by Mark Wilkinson): the links below
  the dashboard cards (printable documents, Gonzalo's XML lists) are light on the dark green instead
  of dark blue; the three cards (now *Loaders*, *Add Data*, *Query Data*) share one row, one height
  and one width; the printable-documents table, and the dashboard's pending-requests table, sit in a
  white box like the other pages instead of black text on the green.

### Security
- The app no longer prints every login and password at startup. A leftover debugging line
  (`warn USERS`, present since the first version) wrote them to standard error, which in Docker goes
  to the container log. Deleted at Mark Wilkinson's request; the configuration guide said the log held them and now says it does not (English and Spanish). Anyone who could read the container log
  of an earlier version could have seen them: consider changing the passwords in `CBGP_USERS`.

### Docs
- **New Workflows page** (English and Spanish), requested by Mark Wilkinson: what happens after a
  member sends an Alta, a Baja or a Project Application. An overview for administrative staff (a
  map of the three routes and five plain-language points) and the same routes step by step for
  technical staff, each step with the ontology construct that causes it. Mark reviewed the drawing
  and chose its wording (for example "automatically assigned", "Email notification", "Accept or
  reject request", "Member status Pending (still)", "Print Alta PDF for signatures", "Projects
  Office", and the split into an administrative overview and technical details). The map is two
  SVGs (`_static/workflows/overview.svg`, `overview.es.svg`) drawn by `docs/make_workflow_svgs.py`.
- Staff requests guide: printing the Alta and Baja sheets; data model example shows both sheets.
  Spanish translations updated. Also recompiled two Spanish catalogues Sara had updated without
  recompiling (`admin/search_and_queries`, `backup_and_migration`).
- Spanish docs repaired. `philosophy.po` had not parsed since 2026-12-16 (lines that had lost their
  quote marks), so the Spanish philosophy page still showed its older translation; `installation.po`
  and `backup_and_migration.po` had quotes garbled to backslashes (`\cron\`, once in an English
  line). Fixed the quoting and three glued words without changing the translation's wording, and
  recompiled every out-of-date catalogue (`philosophy`, `index`, `installation`,
  `backup_and_migration`, `admin/data_entry`, `admin/index`), so Sara's December revisions now
  show. Source references in four catalogues no longer carry an absolute path from one machine. All
  Spanish catalogues now pass `msgfmt -c` and match their compiled files. Requested by Mark
  Wilkinson.

Design by Mark Wilkinson: he spotted that the first Alta sheet mixed three processes (Alta, Baja,
Cambio) in its *Motivo* boxes, and decided one sheet per process, Cambios left to Administration,
Baja printed from the member record with a hand-written reason and the same two signatures, and no
gender on the sheets. He also asked to keep the template generator permanently: it is now in
CBGP-Paper-Forms (`generador/`).

### Tests
- 1659 examples, 0 failures, on several random seeds (MCP tools included). New: the Member form has
  no form-level trigger; the real-ontology trigger specs now use the Alta request form. The specs
  that cover the renamed request vocabulary (`accept!`, `changed_record_key`, `record_key` in the
  MCP tools) were updated with it. `spec_helper.rb` now loads `lib/failure_alerts.rb`, which
  `lib/triggers.rb` uses: `spec/lib/triggers_spec.rb` failed when run on its own.
- 1658 examples (one new: the real Baja template's boxes are all recognised, run only where
  CBGP-Paper-Forms is checked out); the Print-link and check-page specs now cover both sheets.

## [0.23.0] - 2026-12-29

Printable documents: the Alta sheet, filled from the member's record and printed for signature.

### Added
- **Printable documents: the Alta sheet, to be signed on paper.** Every member's page now has a
  **Print:** line with a link to the *Alta sheet (for signature)*: the member's details on one A4
  page, which the member and their PI sign (by hand, or on top of the page in a PDF reader) and the
  Personnel Office files as the official copy. Generic, like the rest of the engine: a form declares
  its documents in the ontology (`local:has-documents`, under the new `document-definition` class),
  each with a label (the link text) and a template **file name** (`local:document-template`). The
  template is a PDF with form boxes, made in LibreOffice and kept in the new private repository
  **CBGP-Paper-Forms**; each box is named after what goes in it (`member_name`, a tick box
  `member_gender=female`, `doc_date`). Answer labels come in the template's own language, dates as
  dd/mm/yyyy. `lib/fill_pdf.py` (pypdf + reportlab) fills it and **fixes the values on the page**:
  they are drawn in an embedded Unicode font (so names like Ćužić or Dvořák print as written) and
  the boxes are removed, so nothing can be edited afterwards; a correction means correcting the
  record and printing again. Nothing is stored, and the browser is told not to keep a copy.
  Administrators only.
- **A page that checks the templates** (*Printable documents*, linked from the dashboard): every
  document the forms offer, whether its template is on this server, and any box whose name matches
  no field, or no answer of that field (such a box prints empty).
- `DOCUMENT_TEMPLATES_DIR`: the folder the templates are read from. `docker-compose.yml` sets it to
  `/templates` and mounts `./paper-forms` there, read-only. **Templates go live by hand**: after
  review, someone with access to the server copies the approved `.pdf` into that folder; nothing
  updates it automatically. A missing template gives a clear "Template not available" page naming
  the file, instead of the link silently disappearing. `DOCUMENT_PYTHON` (optional) runs the filler
  with another Python, e.g. a virtualenv outside Docker.
- The Docker image adds `python3-pypdf` and `python3-reportlab` (Debian packages); the font is the
  DejaVu Sans it already had for the charts. CI installs the same packages.

Design decisions by Mark Wilkinson, who also supplied the real-world process (who prints, who signs,
how signatures are added, where the sheet is filed): a generic engine feature rather than a separate
app; templates made in LibreOffice by the admin team and kept in a private CBGP repository (he named
it); values locked; the sheet always printable, whatever the record's state ("clicking the button is
a human decision"); templates deployed by hand after review ("nothing happens without someone
deciding that it will happen"); every ontology class under a parent class (the three triggers moved
under the new `trigger-definition`). He also stopped a detour into measuring package footprints in
favour of the usual plan-then-build process.

### Tests
- 32 new examples for the printable documents (`spec/lib/documents_spec.rb`,
  `spec/documents_routes_spec.rb`), with an invented fixture template. Those that run the filler need
  a Python with pypdf and reportlab: skipped locally without one, a failure on CI.
- **21 tests failed after the ontology made "External code" required on every project form**
  (CBGP-Ontology `33ddd6a`, Sara, at Laura's request). The tests' sample projects now include
  `project_external_code`, the Research form's expected required set lists it, and the offline
  copy of the ontology (`spec/fixtures/cbgp-application-ontology.owl`) is refreshed to match
  the live one. The ontology itself was fine (it passes `check_ontology.rb`); only the tests
  were behind. Suite: 1625 examples, 0 failures.
- Removed `RSpect test error.zip` (the CI log Sara committed so we could see the failures).

## [0.22.0] - 2026-12-22

The AI agent's pictures now last: a short link instead of an attachment that Hermes loses on a page reload.

### Fixed
- **The agent's timelines and charts vanished from the chat after a page reload.**
  `render_timeline`, `chart_over_time` and `chart_breakdown` sent their PNG as an MCP image
  block. Hermes saves such a block in a cache it clears, so after a reload the chat showed only a
  file name. The three tools now save the PNG on this server and return `image_url`, a short link
  (`APP_BASE_URL/mcp/images/<random UUID>.png`), with the markdown line the agent should copy into
  its answer. The link opens without a login (the random UUID is the key, and the server is only
  reachable on the institute network), keeps working after a reload and after the container
  restarts or is replaced, and the picture is deleted after one year, since it can show personal
  data; an expired link says so (410). The image block is no longer sent, which also makes the
  result much smaller. If a picture cannot be kept (no `APP_BASE_URL`, or a folder the
  application cannot write), the tool attaches the image as before and a failure alert says why.

### Deploying this version
- Create the picture folder next to `docker-compose.yml`, owned by the container's user, before
  recreating the container: `sudo install -d -o 999 -g 999 mcp-images`. The compose file mounts it
  at `/server/mcp-images`; the Dockerfile now fixes the user's id at 999 (what it already was).
- Check that `.env` sets `APP_BASE_URL` to the public address.
- New image tag `markw/cbgp-databases:0.22.0` (the Dockerfile changed). After deploying, `/reload-mcp` in Hermes and open a new
  chat: the tool descriptions changed.

### Thanks
- Mark Wilkinson diagnosed the problem: he compared the CBGP Hermes with the FLAIR-GG one, where
  pictures written into the mounted workspace persist, and found that only the image cache was
  being cleared. He also made the design calls: link only, no image block; anyone with the link
  may open it; keep pictures for one year; and give all the drawing tools the link, not just
  the timeline.

## [0.21.2] - 2026-12-21

First fix from the beta test.

### Fixed
- The active-members XML feed (`/cbgp/active-members`) now gives each
  member's CBGP ID as `<id>`. It gave the record's internal identifier, which
  the institute's web pipeline cannot use: the website identifies a person by
  the CBGP ID (the old system's `ID_Unico`), and new members' IDs continue
  that same sequence.

Thanks to the institute's IT team for testing the feed during the beta and
reporting the problem, and to Mark Wilkinson for confirming that the web
pipeline never needs the internal identifier.

### Changed
- Documentation (Spanish): Sara reviewed the Spanish text of the Configuration
  and Backup and migration pages; the compiled catalogues (`.mo`) now match
  her edits.
- Python cache folders (`__pycache__/`) are no longer offered to git.

## [0.21.1] - 2026-12-18

Fixes found while testing 0.21.0 end to end on a local copy of the production setup, with the
real data load, before the beta. **Needs the matching CBGP-Ontology commit** (the "form not
found" page's texts, and the institute's name in the description of the records): push the
ontology first and check that w3id.org serves it before pushing this code.

### Fixed
- **Search missed names with letters outside Spanish.** The accent-insensitive search knew the
  accented forms of only eight letters (a, e, i, o, u, n, c, y), so "cuzic" did not find
  "Ćužić" (there was nothing for ž), and the same was true for š, ř, ł, ğ, ş and many more. The
  accented forms are now worked out from Unicode for every Latin letter. Found by the AI agent
  (MCP) test: a search for a real member returned nothing.
- **Two publications were dated 1900.** For DataCite DOIs the import read only the "created" date,
  and some DataCite records (here the journal VITIS) have only "issued". It now takes "issued"
  first, then "created". The two stored records are corrected through the normal edit path.
- **Searches could come back empty, and the AI agent's start-up preparation could fail, in the
  first seconds after a restart.** The SPARQL library's query parser is not safe when two threads
  use it at once (3 failures in 160 parses with 4 threads), and the app has background threads
  that read the ontology (the AI agent's preparation at start-up, the ORCID look-ups after a bulk
  DOI load). Parsing now takes a lock; it takes milliseconds. Found because the test suite started
  failing at random once the local `.env` held an MCP token.
- **A link to a form that does not exist stopped the page with an error** and emailed a failure
  alert. It now shows "Form not found" (status 404), with no alert. Two new interface texts in the
  ontology (`ui_form_not_found_*`).
- **The page footer and the description of the records named the institute UPM-INIA/CSIC.** Now
  UPM-CSIC.

### Security
- **A user account can now only use the user-facing forms.** The `user` role was documented as
  "the public-facing submission forms", but in the code it could search and read every record,
  DNIs, birth dates and personal phone numbers included; only writes were refused. That matters
  because the institute shares one user login. Users now get the user dashboard, the user-facing
  forms and the name look-ups those forms declare, and nothing else. The rule is a list of what
  users may open, so a page added later is closed to them until someone decides otherwise. A user
  who reaches the administrators' dashboard (the logo, or `/`) is sent to their own.
- **The user-form route could write any record.** It accepted any form named in the post, and a
  `primary_id` in the post made the save an edit of that record, so a hand-made post from the
  shared login could overwrite a member or a project. It now accepts only user-facing forms
  ("Form not found" otherwise) and always creates a new record.
- **The name look-ups took the field to show from the address**, so a user could ask them for any
  field of any record. For a user account they now answer only the look-ups a user-facing form
  declares.
- **Form contents, DNIs included, were written to the server's log.** Debug output (what a form
  posted, each field's value, each DOI fetched) now goes through `debug_log`, which is silent in
  production unless `CBGP_DEBUG` is turned on. Errors, failure alerts and start-up messages are
  still logged. See "Development output and personal data" in the configuration docs.

### Changed
- **The Cambio (change of category or group) request form is switched off** (form category
  `Disabled` in the ontology) until it can say what share of a person's time a change applies
  to. Mark: a paper Cambio meant for 30% of one person's time was applied to all of it, so the
  form as it stands would repeat the mistake. To be discussed with the personnel office.
- The test suite no longer picks up a developer's real mail server, notification recipients or
  MCP token from `.env`.
- `.sass-cache/` (the compiled stylesheet cache) is no longer kept in git.

### Thanks
Mark decided to run the production setup on the development machine first, "because you are able
to watch it working", and asked for the AI agent tools to be tested as part of the core code; the
first search and date problems above came from exactly those tests. He checked each notification
email as it arrived, decided that user accounts should see only the user-facing forms and that
personal data must stay out of the log, and switched off the Cambio form from his own experience
of a change applied to more of a person's time than intended.

## [0.21.0] - 2026-12-18

**Needs the matching CBGP-Ontology commit** (request forms and their interface text; the CBGP
ID numbering, the photo-ID trigger and its interface text; the Member form's numbering, trigger
email subjects and email interface text; the project announcement form's trigger; corrected form
names; the error and record-not-found pages' texts). Push the ontology first and check
that w3id.org serves it before pushing this code.

### Fixed
- **A link to a record that no longer exists stopped the page with an error.** An old link or
  bookmark, or a link to a record merged into another, showed the error page and (with the new
  failure alerts) emailed the people who run the server. It now shows "Record not found" (status
  404), explaining that the record may have been merged or removed and that its earlier versions
  are in the history, and sends no alert. Two new interface texts in the ontology
  (`ui_record_not_found_*`).
- **A book was not loaded once one of its chapters was.** The publication import's "is this DOI
  already loaded?" check used the ordinary search, which finds DOIs that *contain* the one asked
  for, so a book's DOI (`10.1007/978-3-319-05687-6`) counted as loaded after a chapter's
  (`...-6_15`). The full 1667-DOI reload for the beta skipped 3 books this way. The check now
  requires the same DOI, ignoring case. The books are loaded.
- **Names with an accent sent as a separate character were missed by search.** Some publisher
  metadata writes "Jiménez" as "Jime" + a combining accent + "nez" (and í as a dotless ı + accent,
  the LaTeX way). It looks identical, but neither an exact match nor the accent-insensitive search
  found it: a search for one author missed 1 of 13 copies of his name. The save now stores every
  text value composed (Unicode NFC, in `sparql_literal`), for forms and loaders alike; the 23
  affected publications in the dev store were rewritten, one checked first.
- **The bulk DOI load's background ORCID step added authors to a publication without replacing
  it.** When it finds a member's ORCID, it adds that ORCID to the member's publications; it saved
  each one as a new record into the existing record's graph (no old version given), so the change
  had no history entry and the record gained a second created and modified date. It now saves an
  edit, as the script version of the same job already did. Not seen in the data: tonight's import
  did not take this path, and both stores have no record with two such dates. Found while answering
  Mark's question about how exposed the DOI bulk load is to a failed save.
- **A save whose value was refused could leave the record with no live version.** Saving an
  edit moved the old version into history first and only then built the new one, which is where
  an invalid value (such as an empty date) is refused: the old version was gone and the new one
  never written. Every value is now checked before anything is moved. Web form saves check their
  input earlier, so this mainly threatened utility scripts; it was found when one did exactly
  this to a member record during a data fix (restored the same evening). Mark asked for it to be
  fixed before anything else.
- **The personnel loader read the history file as ISO-8859-1; it is Windows-1252.** The two differ
  only in bytes 0x80-0x9F, which Windows-1252 uses for letters and punctuation: a "ž" in a surname
  was stored as an invisible control character, and dashes and curly quotes were lost the same way.
- **An accented letter could be stored as two characters** (a letter, then a separate accent),
  which an exact-match search does not find. Cells from the xlsx exports are now normalized (NFC).
- **A person who came back under a new document number got two records with one CBGP ID.** Three
  people had a passport for an earlier stay and an NIE now. The history file had the passport (its
  CBGP ID found by name in `id_CBGP.csv`) and the active-staff export the NIE (its CBGP ID from
  `ID_Unico`). The personnel loader's check for a name-matched ID on two document numbers looks only
  inside the history file, and the active-staff loader finds a person only by document number, so
  neither saw the clash. Seven more same-name pairs had been held back unmerged on purpose, waiting
  for confirmation.
  - `Curated/same_person_confirmed.csv` (outside git, with the administrators' other answers) lists
    CBGP IDs a person has confirmed as one person; `build_derived_inputs.py` passes it on.
  - `personnel_loader.rb` merges a confirmed name-matched pair, as it already did for an ID the
    administrators gave twice.
  - `activos_consolidation_loader.rb` joins an active person whose document number matches no
    record to the one record holding their CBGP ID, if that ID is confirmed. An unconfirmed clash
    still creates a record, and now goes to the curation report.
  - Dev store reloaded: the ten pairs are ten people, each with both document numbers in their
    history, and no CBGP ID is on two records.
- **Stored values could run as script on an administrator's page.** The widget templates printed
  typed and stored values unescaped (`value="<%= @thisval %>"` and similar), so a value containing
  `"` or `<` sent through a user-facing form broke out of the attribute. Every value printed by the
  30 widget partials and 12 page templates now goes through `h()` (HTML) or, inside a script,
  `js()` (a whole JavaScript literal, `JSON.generate(..., script_safe: true)`); both helpers are in
  `lib/core.rb`. Scripts that built CSS selectors from ids now look elements up by id instead.
  `spec/stored_value_escaping_spec.rb` stores a script payload in six member fields and checks the
  edit page shows it as text; it fails against the old templates. Every inline script on the
  main pages was parsed after the change.
- **Saving a record whose identifier already belonged to a record corrupted that record.** The
  save looked up a form's identifier (a member's DNI, a project's internal code, a DOI) and
  adopted any match as the record being saved. A *new* entry then took the existing record's id
  but deleted nothing, so its values were added into that record: two values for each field,
  and no history entry. An *edit* that typed another record's identifier deleted itself into
  that record. The lookup was also a "contains" search, so a new project `P-12` matched an
  existing `P-123`. Every spec stubbed the lookup, so this path was never tested.
  - Now the record being saved is decided only by the form: the record it was opened on, or a
    new one.
  - The lookup is exact.
  - On an admin form, an identifier that belongs to another record is refused, with a link to
    open that record.
  - A user-facing submission is never attached to an existing record: it stays a separate
    request for an administrator to apply.
- Validation error messages are now HTML-escaped where they are shown. Some of them include what
  the user typed.
- **Listing or loading records got slower as the store grew, and publications stopped loading
  at all.** `fetch_datasets_raw_data`, which reads every record a list page, audit or loader
  shows, had two problems:
  - Each field was looked up from an unbound record, so Virtuoso scanned every attribute link in
    the store for each field of each record. Members got slower as publications were added
    (50 members: 7.0 s, now 0.4 s).
  - With one OPTIONAL per field, several multi-valued fields on the same record came back as
    their cross product. The 2021 ICTV *Negarnaviricota* taxonomy update (251 authors, 223
    affiliations) alone came to about 112,000 rows. All publications together came to about
    563,000, and the fetch timed out.

  The query now binds the record first and returns one row per stored value. All 1,002 members
  load in a few seconds, and all 1,664 publications in about 4.5 s. Its results were compared with the old query's
  for all 1,002 members and the first 400 publications, record by record, and were identical.
- **One bad DOI no longer stops a bulk DOI import.** A DOI that raises is reported as failed,
  with the reason, and the import continues. Before, a single mEDRA DOI stopped an import of
  1,667 DOIs at number 1,641.
- **The OpenAIRE parser no longer crashes on a publication with no date of acceptance.** The
  date is left unset instead of raising `Invalid date: ""`.
- **The `/cbgp/active-members` feed failed for everyone (500)** because 9 members store a research
  group as its old description ("…: Phytopathogenic bacteria"), which the personnel loader keeps
  when it is not yet an answer in the ontology. The feed's label lookup refused it as an id. Both
  XML feeds now print such a value as it is, through the same safe lookup the search pages use.
  - Both feeds now escape every value, so a `&` or `<` in a name can no longer make the XML
    invalid.
  - `<tlf_despacho>` (office phone) printed the office again; it now gives the office phone
    number.
  - Refreshing the ontology now also clears the cached answer labels, which search results and
    the feeds use; before, a relabelled answer kept its old label until a restart.
- A timeline spec passed only because `rsvg-convert` was missing: with no PNG, the tool fell
  back to the HTML page. It now asks for the HTML page explicitly.

### Added
- **Failure alerts (`FAILURE_ALERT_TO`).** Mark asked that anything going wrong be emailed to the
  people who run the server. A new `.env` setting lists them, and `lib/failure_alerts.rb` emails
  them when a page fails with an error, when a database store does not answer (some pages, such as
  the dashboard's pending requests, quietly showed an empty list instead), when a trigger's email could not be sent (the record is
  still saved), and when an AI-agent (MCP) tool fails unexpectedly. Until now these were only in
  the log. A page that fails now shows a short error page in the user's language (three new
  interface texts in the ontology, `ui_error_*`) instead of a bare "Internal Server Error". The
  same problem is emailed at most once an hour, and the next email says how often it happened in
  between. Alerts give the page, the account and where the code failed, never form contents or a
  page's query string. The documented nightly backup script now alerts the same list (it had its
  own `BACKUP_ALERT_TO`), and Backup & Migration has a new check that the application is running,
  which emails once when it stops answering and once when it answers again. Documented in English
  and Spanish. Needs the matching CBGP-Ontology commit (the error-page texts).
- **The CBGP ID is assigned automatically when an Alta request is sent.** A new ontology
  annotation, `local:numbers-field`, on a form names a field the form numbers: on a record's
  first save it gets the highest whole number ever stored for that field, in the current or the
  history store, plus one, and it keeps that number on every later save. The Alta form numbers
  `member_cbgp_id`; the field is read-only there, with a note (`ui_entry_number_assigned`) that
  the number is assigned on sending, and anything posted for it is ignored. The admin Member form
  numbers the same field, so nobody types a CBGP ID anywhere: a member added there directly, or
  an existing member with no CBGP ID, gets the next number on the record's first save after this
  change, and a member with a number keeps it.
  - Saves that number a field run one at a time (`NUMBERING_LOCK`), so two requests sent at once
    cannot get the same number.
  - Applying an Alta to a member who already has a CBGP ID (someone coming back) keeps their
    number; the request's goes unused.
  - Rejected and deleted requests keep their numbers, so the sequence has gaps; the docs explain
    why, for whoever uses the IDs.
- **The photo-ID email is back.** The `active` answer of member status has a trigger again: when a
  member becomes Active, `photo_id_scheduler` is emailed. A new annotation,
  `local:trigger-includes-field`, lists the fields the email shows (here name, surname(s),
  research group and CBGP ID), in form order, as labels rather than ids. Saving a member who is
  already Active sends nothing.
- `check_ontology.rb` (CBGP-Ontology) reports a `numbers-field` that is not one of the form's own
  fields or is also calculated by the form, and a `trigger-includes-field` that is not a field.
- Tested end to end in the app: three Alta requests got 3331, 3332 and 3333 (a forged 9999 was
  ignored); a rejected one kept its number; applying one created a Pending member with 3331;
  setting it Active sent one email with the four fields, through a local capture-only mail server.
- **`utilities/assign_placeholder_cbgp_ids.rb`: a low CBGP ID for past members whose ID was never
  found.** Run last in a reload. Each Historical member without a CBGP ID gets the lowest number
  never stored (the lowest ID in use is 206, so these come from 1 upward), in a fixed order (start
  date, end date, surnames, name, DNI/NIE/PAS) so a reload gives the same numbers, with a history
  note saying the number was assigned during the load. Left blank, such a member would get the next
  high number the first time the record was saved. An Active member without an ID is reported, not
  numbered, and so is anyone whose same-person pair is still unconfirmed (`--pending`, the
  personnel loader's report). New numbers are still highest + 1. After the dev reload: 17 members,
  IDs 1-17 (16 once one turned out to be a returning member with a real ID); one record was written
  first and its whole state compared before and after.
- **Our own status decisions are part of the reload (`Curated/status_decisions.csv`).**
  `build_derived_inputs.py` adds them to the curated statuses (the administrators' answer wins if
  both exist), and the personnel loader leaves the end date unset when a decision has none. First
  use: the 3 members no source and no administrator could resolve are Historical, as Mark decided
  (applied on the dev store too; each record gained only the status).
  The active-staff loader (`activos_consolidation_loader.rb`) now applies them too: the
  administrators told us a baja is sometimes reported to them late, so someone who has left can
  still be in the active-staff export. A decision for such a person replaces the "active" the
  export implies, with the end date given. First use: one member, confirmed by the administrators
  (applied on the dev store too; the record gained only the status and the end date).
- **Letters lost by the personnel export are restored.** The history file is Windows-1252, and a
  letter it cannot hold (Czech, Croatian or Turkish letters, for example) was saved as "?". `Curated/text_corrections.csv` lists each
  repair, taken from the institute's xlsx export of the same person, which kept the real text:
  the personnel loader applies it to every value it reads, and `build_derived_inputs.py` refuses a
  repair that matches nothing. Mark asked for every obvious fix, not just the two names he had
  seen; the xlsx check found a third name and showed one guessed letter was wrong.
- **Our own CBGP ID decisions are part of the reload (`Curated/cbgp_id_decisions.csv`).** A
  document number given an ID by us, not by the administrators (whose answer wins if both exist);
  the loader merges two document numbers with one ID as one person. First use: a 2025 stay that
  had no ID (its damaged surname matched nothing) is the same visiting student as a 2024 stay with
  ID 3173, as Mark decided.

- **Trigger emails have a subject per trigger, set in the ontology.** A new annotation,
  `local:trigger-subject`, gives a trigger's subject line once per language; it may use `%{form}`
  and the fields the trigger lists (`%{member_name}`), filled in when the email is sent. A trigger
  without one gets "Action needed: " and the form's name. `EMAIL_SUBJECT_PREFIX` (default
  `[CBGP]`, empty for none) goes in front of every subject. The email's other lines are interface
  text in the ontology too, and the email is written in the language of the person whose action
  sent it. `check_ontology.rb` reports subject placeholders that differ between languages or name
  a field the trigger does not list. Because the ontology is public, the annotation's own comment
  and the docs say trigger texts must never contain personal data.
- **A trigger's recipient key can send to several people.** A `TRIGGER_RECIPIENTS` value may be a
  JSON list or a comma-separated string.
- **Member request forms: Alta, Cambio and Baja.** Staff ask, on a user-facing form, for a person
  to be added, changed (category or group, with the date it takes effect) or removed. Each request
  is kept as its own record (`memberrequest`) until an administrator applies it; the member record
  is never touched by the submission itself.
  - On the request's page an administrator sees its state (Pending, Applied, Rejected) and the
    members that share its identifier (DNI/NIE/PAS, compared exactly; never a name). They can
    apply it to that member, create a new member from an Alta when nobody matches, or reject it.
  - Applying copies every field the member form also has (a blank request field leaves the
    member's value alone), sets fixed values (an Alta creates the member as **Pending**, a Baja
    makes them **Historical**), and saves the member as a new version. Request fields the member
    form has no place for, such as the date a change takes effect, go into that version's history
    note. The request then records which member it was applied to.
  - The dashboard lists pending requests. All three forms notify the same recipient key.
  - Nothing here knows about members: a form is a request form because the ontology says so
    (`local:applies-to`, `apply-may-create`, `request-status-field`, `request-target-field`,
    `has-apply-settings`). New in `lib/requests.rb`, the request panel and two admin routes.
  - Tested end to end in the running app (Alta creating a member, Cambio with its history note,
    Baja, Reject, a refused forged "create" on a Baja, a refused second apply), and by 20 new
    specs. A new member status, Pending, comes with it.
  - New documentation page, **Request Forms** (EN + ES): the Centre's member requests as a worked
    example, then the general recipe for another institute, with an illustrative seed-bank
    example and the limits worth knowing.
  - The ontology checker (`check_ontology.rb`, CBGP-Ontology) now validates request forms, so a
    slip shows before publishing instead of when someone presses Apply or Reject: a missing or
    unknown target, status or target field; status answers without exactly one each of
    pending/applied/rejected; requests stored with their target; no identifier in common with the
    target; an apply setting for a field the target does not have. 8 new checker tests; Sara's
    README explains each new message.
- **`search_history`, a new MCP tool: find records by a value they hold now or held in any earlier
  version**, including a field that has since been removed from the form. The search page and
  `search_records` are built from today's ontology, so they cannot see either. It reads the
  current store and every history snapshot (two queries in all), merges consecutive versions with
  the same value into one period, and says whether each record still holds the value. An unknown
  field name gets back the list of removed fields that still have stored values. The search page
  documentation (EN + ES) has a note on this edge case. Adds about 550 tokens to every model
  request (all tools: ~7,860).
- **Export the whole store, with its history, to one CSV per form, and load it back**
  (`utilities/export_store_csv.rb`, `utilities/load_store_csv.rb`). One row per version; history
  versions keep their original timestamps and change notes. A YAML map can rename, drop or
  recode fields on the way in, so a from-scratch reload onto a changed ontology starts from the
  export instead of the institute's original spreadsheets. The loader checks everything first and
  refuses to write into a store that already holds that form's records. Proven by a full round
  trip into empty stores: both stores came back quad-for-quad identical (211,849 current and
  151,488 history quads). The first attempt was not identical: stored empty strings were dropped.
  An empty value is now written as `""` and a missing one as an empty cell.
- **`utilities/apply_curated_orcids.rb`** applies a CSV of administrator-checked ORCIDs to members,
  matched by CBGP ID only, with format and checksum validation. It skips an ORCID already on
  another member, and reports a record that already has a different one.
- `record_insert_query` (in `lib/queries.rb`) builds one record's triples for any target graph,
  which the loader uses for history versions. `write_dataset_to_db` takes an optional `note:` that
  is added to the history entry of the version it replaces.
- **The personnel reload applies the administrators' curated answers.** `build_derived_inputs.py`
  reads an optional `Curated/` folder of returned curation workbooks and recorded corrections.
  It writes `cbgp_id_curated.csv` and `status_curated.csv`, which `personnel_loader.rb` takes as
  an optional 4th argument. People the administrators gave one CBGP ID under two document
  numbers now load as one person. Typical causes are a passport and then an NIE, a DNI typo, or
  a row entered twice. The kept number is the one in activos, else a valid DNI/NIE (check
  letter), else the most recent. **A name match never merges anyone.** An ID that the legacy,
  name-keyed `id_CBGP.csv` gives to two document numbers is withheld from both and reported for
  curation, because identically named people are common. Result: 169 -> 893 people with a CBGP
  ID, all distinct (before, 7 IDs were each on two people); status anomalies 88 -> 3.
- **Real institute data, loaded and verified for the first time**: personnel (change-log history
  + the true current-activity snapshot, reconciled against each other), a sample of real DOIs
  cross-referenced to personnel by ORCID, and a reproducible build pipeline
  (`utilities/build_derived_inputs.py` + `utilities/personnel_loader.rb` +
  `utilities/activos_consolidation_loader.rb`) that regenerates the whole thing from the
  institute's source files alone.
- **`utilities/audit_data_integrity.rb`**: on-demand check for under-populated current records
  or history with no surviving current version, for any form type.
- **DOI loading now harvests a co-author's self-asserted ORCID** from the publication's own
  metadata onto their member record when they're name-matched but have none on file yet -
  closes future gaps automatically, not just at load time.
- A generic safety net in the write path (`looks_like_silent_data_loss?` in `lib/queries.rb`)
  refuses any update that would collapse a substantial existing record down to almost nothing -
  added after exactly that happened once during today's load (see Fixed).

### Fixed
- `cached_label_for_id` crashed the entire save transaction whenever a stored value didn't look
  like a valid ontology id, instead of falling back to the raw value as its caller already
  expected.
- The personnel name-matcher missed real matches whenever a surname was punctuated with a
  hyphen instead of a space, or a compound given name was abbreviated to an initial - both
  real, routine shapes in journal/DOI-registry metadata.
- `CBGP::Dataset.load_from_graph` silently returned an empty-looking record instead of raising
  when given a graph URI that held no data for it.
- A one-off batch script given the wrong RDF graph URI for an update destroyed every field but
  one on 704 real member records before being caught; recovered from each record's own
  intact history, then the whole load redone from scratch for a clean, reproducible result.

### Changed
- **A smaller Docker image, run as an ordinary user.** The image is built in two stages on
  `ruby:3.2.4-slim`: the gems are compiled in the first, and the image that ships has no compilers
  and none of the unused tools the old one had (`nano`, `cron`, `software-properties-common`).
  Fewer packages means fewer findings to patch after a Trivy scan. The application runs as user
  `cbgp`, not root.
- **The Virtuoso image is pinned** in `docker-compose.yml` to the exact version the data was made
  with (`7.2.17-r25.1-g2850f18-ubuntu`), not `latest`, so a server cannot pick up a different
  Virtuoso by surprise and a copy of the data goes to the same version. Backup & Migration uses
  the same tag.
- **The publication list for a reload comes from the Scopus export.** `build_derived_inputs.py`
  writes `scopus_dois.txt` from the institute's Scopus spreadsheet, so a reload no longer depends
  on a DOI list kept anywhere else.
- **Form names corrected (ontology labels only; identifiers and stored records unchanged).** The
  project announcement form was called "User Project" in both languages: it is now "Project
  Application" / "Solicitud de proyecto", matching its email subject. "Proyecto Personal" (which
  reads as "personal project") is now "Proyecto de Personal"; "Commision" is "Commission" in 7
  English labels; "Investigacion" is "Investigación". The Spanish manual's 10 mentions of the
  form follow. Mark asked for all of these after they were pointed out.
- **Every email is now an ontology trigger; `NOTIFY_TO` is retired.** A user-facing submission on
  a form with no trigger used to go to the fixed `NOTIFY_TO` address, with code-built text. Only
  the project announcement form (`userproject`) still used that path. It now has its own trigger,
  `userproject_new_submission_trigger` (recipient key `new_project_reviewer`), which lists the
  form's fields; so every email is declared the same way and addressed through
  `TRIGGER_RECIPIENTS`.
  - The fallback (`notify_new_user_submission`, `on_no_form_trigger`) is removed. A form without a
    trigger sends no email, and `check_ontology.rb` now warns about a user-facing form with none
    (`user_form_without_trigger`).
  - `NOTIFY_TO` is no longer required. If an older `.env` still sets it, the application says at
    startup that it is ignored. **On upgrade, move its address to `new_project_reviewer` in
    `TRIGGER_RECIPIENTS`.** The other `NOTIFY_*` settings (the mail server) are unchanged.
  - An empty listed field reads "(none)" in the email's language (interface text
    `ui_email_no_value`); it was English in every email.
  - The backup script in Backup & Migration emails its failures to its own `BACKUP_ALERT_TO`.
  - Checked live with a capture-only mail server: an English and a Spanish announcement each sent
    one email to both addresses of a comma-separated key, and its link opened the record with its
    Curate panel. The test records were deleted afterwards.
- **The ontology namespace and the graph-name base are settings, not code.** `ONTOLOGY_NAMESPACE`
  (default `https://w3id.org/CBGP-App#`) and `GRAPH_BASE_URI` (default
  `http://admin.cbgp.upm.es/graphs/datasets/`) replace the literals in `lib/queries.rb`,
  `lib/core.rb`, `lib/history_queries.rb` and `utilities/export_store_csv.rb`; another
  institution's ontology now needs no code change. The application refuses to start on a value
  that is not an http(s) IRI ending in `#` or `/`. `spec/no_hardcoded_namespace_spec.rb` fails if
  either literal reappears in code under `lib/` or `app/`. Checked live with the ontology
  rewritten to another namespace: the forms, search and dashboard behaved the same.
- The `member_cbgp_id` comment saying these IDs are "not the automatically generated ones" is
  removed from the ontology: staff never see record UUIDs, so it could only confuse.

### Documentation
- **Staff Requests**: in bold, before creating a new member from an Alta, search the member list
  by surname, because someone coming back may have a new document number (a passport then, an NIE
  now). Otherwise the same person gets a second record and a second CBGP ID.
- **Configuration**: the namespace settings (set once, before any data is loaded), email subjects
  and their prefix, recipient lists, and the rule that trigger texts carry no personal data. "Admin
  email notifications" is now "Outgoing email": the mail-server settings only, since who receives
  each email is set per trigger. **User Guide**: what the email after a submission contains.
  **Data Entry**, **Staff Requests**, **Request Forms** and **Data Model**: the CBGP ID is never
  typed. `.env.example` lists the new settings. English and Spanish.

Earlier in this release:
- **New page, Staff Requests: the Personnel Office's Guide** (Admin Guide), written for the
  personnel office and translated into Spanish. It covers Alta, Cambio and Baja, first from the
  sender's side and then the office's, setting a member Active, the CBGP ID, and a decision table
  for the case Mark flagged as "an edge-case, but a nasty one": a request whose DNI/NIE/PAS
  matches no member, one member, or several.
- **Data Entry**, **Request Forms** and **Data Model**: `local:numbers-field`, why CBGP IDs have
  gaps, and the photo email. **Configuration**: the two trigger keys in use, and
  `local:trigger-includes-field`; `.env.example` names `photo_id_scheduler`.

Earlier in this release:
A check of every page against the code and ontology as they are now. English and Spanish; the
Spanish keeps Sara's reviewed wording and changes only what the English change required.
- **Data Model** said a record's `dcterms:created`/`modified`/`type` live in the default graph. They
  live inside the record's own named graph (since the Virtuoso move). The text, the diagram and
  the example queries are corrected; the queries were run against the live store.
- **Data Entry**: five Core project kinds (Programa Propio was missing), the fields they really
  share, the rule that an identifier belonging to another record is refused, and a section on
  member requests.
- **User Guide**: the Alta, Cambio and Baja request forms, and that a request changes nothing
  until it is applied.
- **Time Travel**: the calls need a logged-in session; the page said there was no login.
- **Configuration**: the trigger example now names the one trigger in use
  (`new_member_reviewer`); `photo_id_scheduler` was then gone from the ontology (it is back,
  see Added). `.env.example` follows. The startup log lists the configured accounts, passwords included.
- **History & Snapshots**: the AI agent's history tools, and applied requests in the history.
- **Backup & Migration**: the CSV export and reload (`export_store_csv.rb`,
  `load_store_csv.rb`), the route for a changed ontology, and the off-site, encrypted backup
  proposal sent to IT, marked as under consideration.

### Thanks
Mark caught several of today's real findings himself, not just reviewed them after the fact -
spotting a real person missing from the data by checking ORCID.org by hand, questioning why a
~20% "no matching author" rate made sense for papers already known to be the institute's own
(which led straight to finding the 704-record bug above), and catching a stale duplicate report
file before it could go out to the wrong person.

Mark also made the calls on the curated data and the Alta form. He explained the institute's
practice of recording a new arrival under a sponsor's or spouse's NIE until they have their
own, which is what makes "one ID on two document numbers = one person" the right reading. He
chose one form for all Alta motives. His question "are any of these people still active?"
set the priorities: it showed that the 7 shared IDs were all on active people. He challenged
the request design with the returning-member case, which settled it. And he ruled out name
matching anywhere in the engine ("I really really want to stick to the generic rule"), which
also turned 7 merges built on name matches into cases for the administrators to confirm.

Mark also shaped the request forms and the export. His answers set the request workflow: the
date a change takes effect goes into the history note, an Alta creates the member as Pending,
a rejected request is kept as a record, and all three forms notify one place. He proposed a
single consolidated input file instead of merging several CSVs for a reload, and decided it
should be exported from the store, one CSV per form, with history. His question "is the search
complete for fields removed from the ontology?" led to `search_history` and the documentation
note. His follow-up, whether history holds full snapshots, led to finding that the Time Travel
query misses records edited after a field was removed. He also asked for a pull before
committing to the ontology, in case Sara was working on it. After checking that this session's work kept the engine generic, he
asked for documentation other institutes can follow, and for the ontology checker to cover
request forms.

Mark asked for the documentation check and set its rules. Keep Sara's reviewed Spanish, add
Spanish only for new material, and document the backup plan as still under consideration. He
also decided to keep the startup report of the configured accounts as a final confirmation for
the administrator, so the Configuration page now describes it instead of treating it as
something to remove.

Mark set the order of work before the beta: fix the unescaped widget values, bring back the
photo-ID email, and give the personnel office documentation of its own interface. He chose to
assign the CBGP ID when an Alta request is sent rather than when it is accepted, because it
fits the existing model: the number is recorded as pending in the history, and stays there as
rejected if that is the outcome. His question whether numbering needed its own widget type
settled where the declaration lives (on the form, since the CBGP ID question is shared with the
admin Member form). He chose the photo email's contents, and asked for the documentation to
explain why a number is sometimes skipped, for the colleague who uses the IDs.

Mark then made the CBGP ID always automatic ("should always be auto-generated and not
user-editable"), and asked for the list of members still without one, with their status, to
request a patch; it showed all of them are past members. He had the ontology comment about
generated IDs removed, since staff never see those. He proposed configurable email subjects,
agreed they belong on each trigger in the ontology, and added the rule that no trigger text may
hold personal data because the ontology is public. He asked for every hard-coded namespace to
become a setting, to keep the code generic, and for a trigger to reach several addresses, in
anticipation of the Admin team asking for it. He also recorded the personnel office's decision
that project PDFs are sent by email, so no upload feature is needed. His question "isn't
NOTIFY_TO and email-to the same thing?" exposed two ways of addressing the same kind of email; he
decided to unify them at once ("If I was confused, everyone will be confused!"), which retired
`NOTIFY_TO`. He decided that past members with no CBGP ID get low, unused numbers, as a
solution to offer the Admin team rather than a problem to hand them, and asked for the format to be
double-checked (plain numbers, like every stored ID, not zero-padded). His question about why three
CBGP IDs were each on two records led to the loader gap above: he recognised it as the returning
member case, confirmed the ten pairs (knowing several of the people), asked for the warning in the
personnel guide in bold ("an important thing in this database, that might not have been as
obviously important when everyone was using paper"), and asked for the pairs he does not know to go
to HR for validation.

Before the beta load, Mark asked for the save path to be fixed first ("please fix my code first!")
when a refused value left a record with no live version, and relayed the personnel office's
answers on all 11 same-person pairs, including a departure reported late, which led to status
decisions for people still in the active-staff file. He asked for failure alerts to him and IT
before going further, chose who receives each notification, and noticed in the live test that one
database outage sent two emails. He had the mail account's reach checked from outside the
institute network and is raising it with IT. He asked for the MCP tools to be tested as part of
the core code in every full test, and for a smaller, pinned Docker setup before the production
build.

### Upgrading
**New `.env` settings** (see Configuration and `.env.example`): `FAILURE_ALERT_TO` (who is told
when something fails), `TRIGGER_RECIPIENTS` (who receives each notification; `NOTIFY_TO` is no
longer used) and `APP_BASE_URL` (this deployment's address, for the links in emails). Push the
CBGP-Ontology commits first and check that w3id.org serves them. **Rebuild or pull the image**
(`markw/cbgp-databases:0.21.0`). It now runs as user `cbgp`: a bind mount the application must
write to would need to be writable by that user (`./theme` is only read). The Virtuoso image is
now pinned: on a server that already holds data from another Virtuoso version, check the tag
first (Backup & Migration).

## [0.20.0] - 2026-10-13

No ontology change.

### Added
- **Charts for the AI agent**: `chart_over_time` (a count or total over the years: bars,
  stacked, percent, lines, areas) and `chart_breakdown` (by category, as things are now).
  Each fetches the data itself, draws it on the server in the institute's theme and returns
  a **PNG image by default** (the model reads only a file name, not the picture). Two
  shapes: `slide` (16:9) and `report` (3:2, for a Word column). Every chart has a title and
  a caption saying what was counted, when, and how many records were read; records with no
  value appear as "(none)" and anything excluded is reported. `output: html` returns the
  interactive page instead (SVG and PNG downloads in both shapes, and the numbers as a file
  that opens in Excel); `both` returns the page and the PNG. English and Spanish.
- **`aggregate`**: counts, totals and averages by category and by calendar year, computed on
  the server from a lean fetch (a large form takes well under a second). Years can be taken
  from a date, from "active at the end of the year", "active during the year", or spread
  over the years a commitment covers.
- **Branding in a mounted file**: colours, font and footer line come from `theme/theme.yml`
  (or the path in `CBGP_THEME_FILE`), re-read whenever the file changes, validated, with a
  per-setting fallback so a typo never stops a chart. See `theme/theme.example.yml`. Without
  a file the built-in CBGP look is used. The timeline uses the same theme.
- Documentation (English and Spanish): charts, branding the charts, and what each tool costs
  in tokens (`utilities/mcp_cost_report.rb` measures it).

### Changed
- **`render_timeline` now returns a PNG image by default**, like the charts. The interactive
  page made some agents paste its source into their answer; ask for `output: html` to get it.
- The instructions sent to the agent when it connects now cover `aggregate` and the chart
  tools (including "forms that share a storage name are charted together in one call", "call
  one tool at a time" and "never write plotting code"), and the tool summaries open with the
  words people use ("Make a bar chart of ..."). The tools together add about 7,250 tokens to
  every request; the cost report shows where they go.

### Fixed
- **The AI agent's record searches were slow** (5-11 s each, and an agent makes many). Each call
  re-derived, from the ontology, things that only change when the ontology does (every form's
  fields, the label rules, the vocabularies). They are now worked out once per process, kept
  until the ontology is reloaded, and prepared in the background at start-up and after
  `/cbgp/refresh`. A search of 25 records now takes about 0.7 s (3-6 s before); a count takes
  milliseconds. The first question in the first seconds after a start may still wait for that
  preparation (about 15 s in total, in the background).

### Upgrading
**Rebuild the image** (it needs `rsvg-convert` and a font, already in the Dockerfile since
0.19.0). To brand the charts without rebuilding, copy `theme/theme.example.yml` to
`theme/theme.yml` and mount `./theme:/server/theme:ro` (see `docker-compose.yml`). Then in
Hermes run `/reload-mcp` and start a new chat; tool lists and instructions are read when a
session starts. The Spanish text of the new documentation and of the charts' captions has not
had a native read-through, and the colours are sampled from the CBGP logo until official ones
are supplied.

## [0.19.0] - 2026-10-09

**Ontology change** (CBGP-Ontology `bb52835`): every form, and the `cbgp:forms` class,
now has an `rdfs:comment` in English and Spanish saying what its records are. Push and
publish the ontology first; the application reads these, and works (without them) if
they are missing.

### Added
- **AI agent endpoint** (`POST /mcp`, Model Context Protocol). Read-only access for an
  agent such as Hermes: `describe_form`, `search_records` (text, exact value, date
  range, `today`/`hoy`, "or no value", count-only with `limit: 0`; fixed-list values by
  id or by label in either language), `get_record`, `linked_records` (follows the
  ontology's declared cross-references in both directions), `record_history` (versions
  with field-level changes) and `render_timeline`. Nothing in it names a form or a field:
  it all comes from the ontology. Off unless `MCP_TOKEN` is set (bearer token; a blank
  value never means "open"). Only the staff-facing forms are offered. Replaces the first
  MCP design, which was never released.
- **What the agent is told about the data comes from the ontology**: the dataset
  description and each form's description (first sentence in the one-line list, the rest
  on request) are put into the server instructions and the tool descriptions, in both
  languages, cached per loaded ontology (a refresh invalidates it).
- **Timelines**: a labelled "today" line; bars, points and "still going" bars; the page
  has a "Download SVG" link and a "Download PNG" button (made in the viewer's browser);
  `output: png` returns a PNG image instead (made on the server by `rsvg-convert`).
- `check_ontology.rb` warns about a form, or the dataset itself, with no description in a
  required language (`form_without_description`).
- Documentation (English and Spanish): "Asking questions through an AI agent" and the
  `MCP_TOKEN` section in Configuration.

### Changed
- The Docker image installs `librsvg2-bin` and `fonts-dejavu-core` (the PNG converter and
  a font). **Rebuild the image**; without them only the PNG attachment is unavailable.
- `.env.example` lists `MCP_TOKEN`; the login filter lets `/mcp` through to its own token
  check.

### Upgrading
Set `MCP_TOKEN` in `.env` to enable the endpoint, then recreate the container (a plain
restart does not re-read `.env`). The Spanish text of the new page and of the form
descriptions has not had a native read-through.

## [0.18.3] - 2026-10-07

No ontology change.

### Fixed
- **Spanish sessions crashed on any record holding a number or currency value**
  (found on the demo server: searching funding commitments in Spanish gave
  "Invalid value 60.00 for type number"). Stored numbers are canonical ("60.00");
  loading a record - a search result, the edit page, a related-records panel - and
  storing a calculated result both went through the setter that parses what a person
  *types*, in the viewer's notation, and the Spanish form of 60.00 is "60,00". Stored
  values are now always read as canonical (`CBGP::Dataset.reading_canonical_numbers`);
  what a person types is still read in their own language. Only Spanish was affected.

## [0.18.2] - 2026-10-07

**Needs CBGP-Ontology `851d3a0` or later** (live at w3id.org/CBGP-App).

### Added
- **"Today" beside date boxes.** On every search date range, a tick box
  **Today (changes daily)** under each bound searches with the day the search is
  run (a *relative* statement, not a date - the same search tomorrow finds
  different records). A results page that used it says what it was read as and
  that it is not fixed. On the data-entry forms a **Today** button fills the box
  with today's real date; a saved record never holds the word. Documented
  (EN + ES) in Search & Queries and Data Entry.
- **A search is bookmarkable.** The search form still posts, but is answered with
  a redirect to the same search as a plain link holding only the filled-in boxes
  (`/cbgp/query-dataset/<form>?...`), so the results page can be bookmarked,
  shared and re-run; with Today ticked it is re-run as of the day it is opened.
- A second horizontal scrollbar above wide results tables (`table_scroll.js`).
- **Saving goes to the record's own address.** After a save that did not return
  to a search, the record opens at `/cbgp/dataset/<form>/<id>` with a
  "Record saved." notice, so the address is bookmarkable and refresh no longer
  re-submits the form.
- `check_ontology.rb` (CBGP-Ontology) now rejects a primary-id field that is
  repeatable (`primary_id_repeatable`).

### Changed
- `project_internal_code` is single-valued (it is the project's identifier).
  **Needs CBGP-Ontology `851d3a0` or later, which makes it `Single` and adds the new
  interface texts** (`ui_search_today`, `ui_search_today_note`, `ui_entry_today`,
  and the new wording of `ui_typeahead_stored_value`).
- Lookup boxes say "Currently selected value" (was "Stored value") and show it
  prominently; form row titles are smaller.
- Results table: removed an empty first column and a second, nested white card.
- The related-records panel (e.g. a member's other commitments) is now a proper
  white card with readable text and table.

### Fixed
- A single-valued field that received a list (a page opened while the field was
  still repeatable, saved after the ontology made it single) stored the text of
  the list, e.g. `["UI-PROJ-1"]`, silently breaking every lookup by that value.
  It now takes the one value, or refuses several with a clear message.

## [0.18.1] - 2026-10-07

### Fixed
- **Lookup lists (PI, members, other cross-references).** The suggestion list
  stopped working once an accented letter was typed (`Alarcón`) and showed only
  the surname. It is now a purpose-built list (`app/public/js/typeahead.js`)
  that shows exactly what the server returns: matched ignoring accents and
  capitals, each person shown as "Surname(s), Name", with the stored identifier
  beside any two choices that would otherwise read alike. Search is still on the
  surname only.
- New ontology property `local:label-companion` (on the label field, e.g.
  `member_surnames` -> `member_name`) says which fields follow the label; it
  applies to the suggestions, the text beside a stored value and related-record
  lists. **Needs CBGP-Ontology `b1439bf` or later**; without it labels
  are the surname alone, as before. `check_ontology.rb` validates it.

## [0.18.0] - 2026-10-07
Search across every kind of record that shares a storage name ("what projects
are running now?"), Show all records, curating a member's project submission,
dates stored as real dates, Funding Commitments, a rewritten and verified
Backup & Migration guide with a portable export, and a safer Docker image.

**Needs CBGP-Ontology `4a537e5` or later** (live at w3id.org/CBGP-App): this
release removes `project_type` and the project-level `project_dni_nie_pas`,
replaces the Personnel "Responsible PI" with the one shared PI field, makes the
project dates required only once Awarded, and adds interface texts.
**Existing data:** records written before this release hold their dates as
text; convert them once with `utilities/retype_dates.rb` (see Backup &
Migration). **Images before this one** (0.17.0 and earlier) were built without a
`.dockerignore` and contain the build machine's `.env` and local database
files; do not use or publish them, and change any password that was in that
`.env`.

### Added
- **`.env.example`**, the settings template the documentation always told
  people to copy but which did not exist (and which `.gitignore` would have
  hidden); a spec keeps it in step with the settings the code reads.
- **Portable N-Quads export and import for Virtuoso**
  (`utilities/virtuoso_nquads.sh`, with OpenLink's own dump procedure in
  `utilities/virtuoso_dump_nquads.sql`): writes a whole store as gzipped
  N-Quads, keeping every record's named graph, and loads such files into a new
  store. Verified on the real current and history stores: exported and imported
  into brand-new stores, a checksum over every statement of the application's
  graphs matched exactly. It is the vendor-neutral second copy the old GraphDB
  setup had; documented in Backup & Migration (EN and ES), including a weekly
  cron recipe.
- **Documentation brought up to date** (English and Spanish, the whole
  site). New: the search features (the all-types entry, Show all records,
  `today`, "or no value", the "what is running now?" recipe, Record type and
  the value links), curating a member's project submission and the project
  forms, conditionally required fields, typed dates, and interface text in the
  ontology. **Backup & Migration is rewritten for Virtuoso** (it still
  described GraphDB): online backup, cold copy, a nightly script, restore and
  server migration, every command run for real and each restore compared with
  the original store. Corrected: the data-model worked examples (they named
  ontology nodes that no longer exist), the Time Travel examples (fields that
  no longer exist), the DOI importer's matching rules, "Personnel" → "Member",
  export columns. The Spanish pages that were behind (Installation,
  Configuration, Backup) are translated again.
- **Project forms: one shared PI, a Comments box, and two fields removed.**
  Every project form (and the user-facing one) now has the same PI field
  (`project_pi_nie`, a member lookup, required) - Personnel projects had their
  own "Responsible PI"; the user form now says who is responsible for what it
  submits. A free-text **Comments** box (`project_comments`) on the user form
  lets a member pass extra information to the administrators; it is in the
  notification email and carries over to the curated record. Removed:
  `project_type` (the kind of project is decided when a submission is curated)
  and the project-level `project_dni_nie_pas` (people link to a project via
  the beneficiary, PI/co-PI and funding commitments).
- **Curating a record submitted through a user-facing form.** A record still on
  a user-facing (simplified) form shows administrators a panel above what was
  submitted: "review it, then curate it as" a link per Core form stored under
  the same dbname. Choosing one opens the same record under that form (nothing
  changes until saving; "back to the submitted view" is offered) and lists any
  value the submitter entered that the chosen form has no field for. Saving
  re-stamps the record with that form, keeping its primary ID and recording
  the earlier version in the history. Only records on a user-facing form, and
  only for administrators; a curated record's form stays fixed. Generic: any
  dbname with user-facing and Core forms.
- **Conditionally required fields** (`local:has-conditional-requirements`): a
  field can be required only when another field has a given answer, declared
  in the ontology and checked by `check_ontology.rb`. A small note beside the
  field says when it is required. The start and end dates of the project
  forms are now required only once the project is Awarded, so a pending
  application (no dates yet) can be saved.
- **Search across every kind of record that shares a storage name** ("what
  projects are running now", whichever project form wrote them). The Query
  list gets one extra entry per dbname several forms store under ("Projects
  (all types)", named in the ontology, with a generic "<name> (all types)"
  fallback); it is never offered for adding data. Its search form and result
  columns are only the fields all the (Core) forms have in common; each
  record's own form is still shown and its edit link opens it under that
  form. Entirely generic: no record type is named in code.
- **Show all records**: a link on every search page lists every record. A
  search form submitted with every box empty now says nothing was entered
  (and offers that link) instead of "No results found".
- **"Running now" searches**: a date bound may be `today` (resolved when the
  search runs, so a saved link stays current), and every search field has an
  "or no value" tick box (`<field>__orempty=1`) matching records whose value
  fits or is missing - e.g. `project_start_date[end]=today`,
  `project_end_date[start]=today`, `project_end_date__orempty=1` is "started
  and not ended, no end date counts as running". Status etc. combine as usual.
- **Dates are stored as real dates.** Every date was being saved as a plain
  string, and Virtuoso silently mis-answers range searches against them
  ("started by today" returned nothing; "started before 2010" returned 12 of
  22 members). A date-picker field now always counts as a date (even where
  the ontology declared it a string), is validated on save, and is written as
  an `xsd:date`; the search bound is written as `xsd:date("...")`, Virtuoso's
  documented form (the `"..."^^xsd:date` literal form dropped rows against
  the real store). `utilities/retype_dates.rb` converts existing records
  (current and history store; `--dry-run` first). Ontology: seven date
  fields now declare class Date.
- **Search arrows on the edit page** (admins only): beside each field's label, a
  small arrow per value the record currently stores opens the same exact-match
  search as the results-page links, in a new window so unsaved edits are not
  lost. Uses the stored value (not what is being typed) and the same rules as
  the results page (cross-references go to the referenced record; prose,
  numbers, dates and URLs get none). One change in `_question.erb`
  (`field_search_links_html`, `lib/core.rb`); no per-widget changes. Non-admin
  logins see none.
- **Record type column on every search result**: each row says what kind of
  record it is (e.g. "Personnel Project" vs "National and Regional Research
  Projects"), per row, so a search of a shared database such as `project` can
  be read at a glance. It comes from the `dcterms:type` stamp every record
  carries, read for the whole page in one query (`batch_retrieve_record_forms`),
  named with the ontology's own (bilingual) form labels. The type is a link
  listing every record of that form; a record without a stamp shows "-". Also a
  plain-text column in the TSV download. No ontology change.
- **Interface hints follow the selected language** (first step; Spanish drafted,
  pending review by a Spanish speaker): the cross-reference typeahead hint ("Type
  at least 2 characters of the Surname(s) to search existing member..." /
  "Escriba al menos 2 caracteres de «Apellido(s)» para buscar en «miembro»..."),
  its captions (remove / add another / stored value / clear), and the search
  form placeholders and NOT caption. As with every other label, the texts live
  in the ontology: 15 subclasses of the new `cbgp:ui-text`, one per text, each
  with English and Spanish `rdfs:label`s (a `%{name}` in a label is filled in
  by the application). New `ui_text(key, **vars)` helper (`lib/ui_text.rb`);
  `/cbgp/refresh` re-reads them; the record kind named in a hint is the
  ontology's own localized form label. `check_ontology.rb` (CBGP-Ontology)
  now also checks the `%{...}` names match across languages. **Needs the
  ontology change pushed first.** The rest of the interface text (headings,
  buttons, messages, pop-ups) is still English and moves onto the same
  mechanism next.
- **Every value is a link**: each value on
  the search-results table, and in the related-records panels, is a link to an
  exact-match search for itself - a DNI finds that person, a category all
  records in it, a project code that project. Always a search, never a direct
  link to one record, so one rule covers every kind of value. A cross-reference
  value (e.g. a commitment's member) searches the referenced form's key field;
  controlled-vocabulary values link on the stored value while showing the
  label. Plain text, not links: prose (`textfield` widgets, and any value
  containing a line break) and numbers, amounts and dates (judged on widget and
  class); `url` fields keep their own external link. The TSV
  download is untouched. Plumbing: `GET /cbgp/query-dataset/:database` now
  answers as well as POST, and a `<field>__exact=1` sibling parameter (like
  `__not`) makes that one field an exact match - typed searches keep the
  forgiving "contains, ignoring case and accents". New helper `search_link_html`
  (`lib/core.rb`); no new ontology terms. The results table's record link now
  reads **VIEW/EDIT** instead of EDIT: people mostly click it to look at a
  record, and being able to edit it is a bonus.
- **Funding Commitments** (member x project share of salary cost): a new Core
  form `funding_commitment` (own dbname `commitment`) with a member xref, a
  project xref, a percentage, start/end dates and notes. One record per
  member-and-project pair. A changed split is recorded by closing the old
  record (end date) and adding a new one, so the data is a dated ledger.
  Entirely ontology-defined - no commitment-specific code. A Personnel
  Project's beneficiary gets an explicit 100% commitment like any other.
- **Related-records panels** (`local:has-related-records`): a generic
  ontology facet by which a form lists the records of another form that point
  back at the open record, with an optional "sum this field over the rows
  active, warn if it differs from an expected total" rule (`lib/related_records.rb`,
  `_related_records.erb`). Used for a member's commitments, a project's funded
  staff, and a commitment's sibling commitments (`local:related-key-field`).
  - **Warnings look ahead**: checked for today and every future date a record
    starts or stops ("adds up to 110.00 from 2026-10-14"), each change reported
    once; past periods and dates with nobody funded are ignored. Advisory only,
    computed on read, never stored; a 0.05 tolerance covers 2-decimal rounding.
  - **Shown where you need them**: the record page, a notice after saving, and a
    "Check these" banner on commitment search results (one check per member,
    capped at 40 with a note when more were not checked).
  - Fails open - a bad panel declaration can never stop a record opening.
  - "Add a new ..." in a panel opens pre-filled with the link back to the open
    record (`?<questionclass>=<key>` accepted on a blank add form for
    cross-reference fields only - `CBGP::Dataset#prefill_references`).
- **URL widget** (`cbgp:url`, object class `URL`) and the **Application URL**
  field (see Changed). `parse_http_url` / `valid_http_url?` / `url_link_html`
  in `lib/core.rb`.
- `number` widget class in the ontology (the locale-aware `_number.erb` widget
  already existed in code with no ontology widget type).
- **Saving an edit returns to the search results** it was reached from (new
  `GET /cbgp/last-search/:database`; delete uses the same helper) with a
  "Record saved." notice, plus a warning when a panel is out of balance. A new
  record, or an edit not reached via a search, still shows the saved record.
  The results page now actually displays flash messages (it never did, so
  "Record deleted" was never seen).
- **Cross-reference search boxes say what they search** and that nothing
  happens before 2 characters, from the field's own ontology label - e.g.
  "Type at least 2 characters of the Surname(s) to search existing member..."
  (on add/edit and search forms, including "add another" rows).
- **Search forms get the same name typeahead as the add/edit forms** for
  cross-reference fields (search by surname; the stored NIE is what matches).
- `:references_label` in `CBGP::Dataset.fields_for` field descriptors.
- Generic **dbname fallback**: `get_questionnaire_sections_query` (hence
  `fields_for`, `key_method_for_form`) resolves a shared `local:dbname` that is
  not itself a form class (e.g. `project`, since the project-fields split) to
  the union of its forms' fields; `fields_for` de-duplicates a question class
  that sits in several sections. Without it a cross-reference to `project`
  loaded zero fields and stored UUIDs.
- **Ontology checker**, in CBGP-Ontology (`check_ontology.rb`,
  `test_check_ontology.rb`, `SARA_README.md`) - standard-library Ruby, no gems.
  Reports by class name and **line number** any label with no language tag,
  any labelled class missing an English or Spanish label, a blank label, a form
  with no `form-category`/`dbname`/`has-fields`, and a `form-category`/`dbname`
  without `xml:lang`. Exit status 1 on errors. Untagged comments and duplicate
  labels are warnings only (untagged comments are simply not shown to users and
  are often deliberate editor notes). This repo has the gate
  (`spec/lib/ontology_check_gate_spec.rb`): the suite fails, naming the class,
  if the ontology file it loads has an error.
- **Readable SPARQL errors**: `CBGP::SparqlClient` (read clients) and the update
  client now show Virtuoso's own message plus the offending query. Previously a
  rejected query surfaced as an unrelated `Encoding::CompatibilityError`
  whenever the reply or the query had a non-ASCII character (sparql-client
  joins the raw-byte reply with the UTF-8 query text to build its message).
  e.g. `Virtuoso 37000 Error SP030 ... End-of-line in a short double-quoted
  string ... SPARQL query: SELECT ...`.

### Changed
- **`project_application_code` -> `project_application_url` ("Application
  URL")**, a full link to the call (e.g. the European Commission topic page
  with its query string), not the call identifier - requested by the admin
  team. Only a complete http(s) address is accepted; a bare identifier, `www.`
  addresses and `javascript:`/`data:`/`ftp:` URLs are refused with a message,
  never "fixed up" or guessed. **Required on all project forms**, private
  projects included (by decision: any real address will do - keep the interfaces
  consistent), **and on the user-facing project form**, which previously had no
  required fields at all. Stored as typed (trimmed); shown as a
  `target=_blank rel="noopener noreferrer"` link in search results and beside
  the field when editing; plain text in the TSV export; searched as a text
  filter. Whether a valid link goes to the right place is not checked.
- Project-side member cross-references key on the member's **DNI/NIE/PAS**
  instead of ORCID (not every member has one): `project_pi_orcid` ->
  `project_pi_nie`, `project_main_copi_orcid` -> `project_main_copi_nie`,
  `beneficiary_orcid` -> `beneficiary_nie`,
  `personnel_project_responsible_pi_orcid` -> `personnel_project_responsible_pi_nie`
  (classes, methods, labels); `project_dni_nie_pas` is now a member
  cross-reference too. `publication_cbgp_authors` deliberately stays on ORCID.
  No data migration - the database held no real data.
- `member_projects` (free text, unvalidated) removed from the Member form; a
  member's projects are now derived from their commitments.
- Search results HTML-escape cell text (it was printed raw).
- The cross-reference widget HTML-escapes stored and pre-filled values (it
  printed them raw).

### Fixed
- **The Docker image no longer contains secrets or local data.** There was no
  `.dockerignore`, so `COPY . /server` put the real `.env`, the whole local
  Virtuoso database (`virtuoso-data/`), the built docs and `.git` into every
  image (about 233 MB of application directory, now 1.3 MB). Added a
  `.dockerignore`, with a spec that keeps the secrets out.
- **A record is always edited under the form that wrote it.** Opening
  `/cbgp/dataset/<dbname>/<id>` (e.g. `project`, which several forms share) showed
  the fields of every form on that dbname, and saving it would have stamped the
  record with the dbname instead of its real form, dropping it out of that
  form's searches. It is now redirected to `/cbgp/dataset/<its form>/<id>`
  using the record's `dcterms:type` stamp (`get_record_form`); records with no
  stamp open as before. Surfaced by the new search links (a search of `project`
  links its results to the `project` URL).
- **Records were stored under the form name instead of the form's shared
  `local:dbname`.** `write_dataset_to_db_query` took the storage "database" from
  `dataset.form_type` (the specific form), so a `personnel_project` was written
  to `.../personnel_project/context/<id>` and was invisible to any search or
  cross-reference lookup on the dbname `project`. Now written under the dbname
  (`storage_dbname_for`), with `dcterms:type` still stamping the true form.
  Found by a live smoke test; unnoticed only because no project records existed.
- **Search of a multi-form dbname found nothing**: `execute_search` now takes a
  form or a dbname - a form is searched under its dbname and restricted to the
  records that form wrote (`dcterms:type`); the dbname covers every sharing form.
- **The external-primary-id upsert lookup** searched the form name rather than
  the dbname and was handed a whole Array for a repeatable primary-id field
  (`project_internal_code`), which Virtuoso rejected (a 500).
- **Searching a repeatable field** (an Array of values) built an invalid regex
  and 500'd; each non-blank value is now its own term and blank rows are ignored.
- **A double quote or backslash in a search term broke the SPARQL query**:
  `sparql_regex_escape` emitted `\\"` for a quote (ending the string literal
  early) and three backslashes for a backslash. The old spec only checked the
  output *contained* `\"`, which `\\"` also does; the new specs check the query
  parses.
- **The cross-reference typeahead offered `["ABC-1"]`** (an Array's `to_s`) as
  the value to store when the referenced key field is repeatable (a project's
  internal code): now one plain suggestion per key value.
- **The European and Private research project forms were missing from the Add
  and Query menus**: their `form-category`/`dbname` had no `@en` tag and the
  menu query matched `"Core"@en` exactly. Tagged in the ontology, and the query
  now compares the category as plain text so a missing tag cannot hide a form.

### Removed
- `CBGP::Dataset#validate_references` and the per-field `<method>_target_form` /
  `<method>_key_method` helpers: dead since March 2026 (they read
  `references_target_form` / `references_via_class`, which `fields_for` has not
  emitted since), so the "[FOREIGN-KEY] no match" warning never fired.
  Cross-reference lookup itself is unaffected.

### Tests and docs
- 928 examples (from ~313). About 400 are one parameterised spec,
  `weird_identifiers_spec.rb`: project identifiers (internal code, call title)
  with arbitrary characters - regex metacharacters, quotes, backslashes,
  HTML/SPARQL injection, non-ASCII and real European Commission / ERC / MSCA /
  AEI grant numbers - through search, write, save, panel matching, the
  pre-fill link and page rendering; also run by hand against live Virtuoso.
  Each fix above has a spec that fails without it.
- Docs (EN + ES): `data_model.md` worked example (a record pointing at two
  others, related-records panels); `admin/data_entry.md` (funding commitments,
  web address fields); `admin/cross_references.md`. The Spanish is machine-
  drafted and awaits a manual check.

## [0.17.0] - 2026-08-25
### Fixed
- Test fixtures updated to match Sara's project-fields ontology
  restructuring (the old shared `project` form, distinguished by
  `dcterms:type`, replaced by `european_research_project`/
  `national_regional_research_project`/`private_research_project`/
  `personnel_project`): `display_labels_spec.rb`, `dcterms_type_spec.rb`,
  `history_capture_spec.rb`, `dataset_classes_currency_spec.rb`,
  `search_accent_spec.rb`, `form_required_fields_spec.rb`,
  `form_defaults_spec.rb`, `form_formulas_spec.rb` all re-anchored to real
  fields on the new forms. Confirmed the application itself has zero
  hardcoded field names anywhere in `lib/`/`app/` - only these test
  fixtures needed updating; the ontology-driven design held.
- A project-wide ontology sanity/validation pass ahead of the beta
  release, checking every form's `local:requires-field`/`local:has-formulas`/
  `local:has-defaults` targets actually resolve, plus every formula's
  Dentaku variable names against real fields. Found and fixed 5 real,
  entirely silent bugs directly in `CBGP-Ontology` (`59d1a2f`, `8870fc7`) -
  none of these ever raised an error, which is exactly why a systematic
  audit was needed rather than relying on the test suite alone:
  - `project_funding_entity` (required on Personnel Project) was missing
    `local:question-order`, so it never rendered or got enforced.
  - Private Research Projects' required-field list pointed at National/
    Regional Research Projects' funding-institution field instead of its
    own - could never have been satisfied as written.
  - European Research Projects' overheads formula referenced a variable
    name matching no real field (naming drift).
  - One formula-definition resource was shared verbatim by European and
    Private Research Projects for `project_cbgp_overheads`, but each
    form's own "total overheads" field has a different name - split into
    two per-form formula resources. Side effect: European Research
    Projects now has a genuine two-step calculation chain
    (`total_funding → total_overheads → project_cbgp_overheads`), which
    `form_formulas_spec.rb` exercises directly with no mocking.
  - National/Regional Research Projects' year 1-4 overheads formulas
    referenced over-prefixed variable names matching no real field.
- `form_defaults_spec.rb`: the ontology's last real `local:has-defaults`
  example was removed by Sara's "clean test fields" pass, leaving that
  mechanism with zero live users. Rather than reintroduce a disposable
  sandbox field purely to keep a test anchored to "real" content (which is
  what kept breaking across two ontology restructuring passes), this spec
  now tests the SPARQL query layer against a small synthetic in-memory
  ontology and the application layer against real fields with a stubbed
  default - decoupling it from future ontology churn permanently.

Full suite: 203 examples, 0 failures, stable across multiple random seeds.

## [0.16.0] - 2026-08-25
### Changed
- **Switched from GraphDB to Virtuoso** as the triplestore, both for the
  current-state store and the SCD history store. Trigger: GraphDB's
  free/open tier returned to requiring periodic license re-registration.
  Verified live against a real Virtuoso 07.20 container (write, read-back,
  and history-snapshot round trips) before committing to the switch.
  - Unlike GraphDB (one server process hosting multiple named
    repositories), a single Virtuoso process is one quad store - so the
    current-state and history stores, kept *physically* separate on
    purpose (see `configuration.rb`), are now two separate Virtuoso
    containers/processes rather than two repositories in one GraphDB
    instance. `docker-compose.yml` runs both, each bind-mounted (not a
    named Docker volume) to `./virtuoso-data/{current,history}` so
    `virtuoso.ini` and the data/log files sit together on the host,
    directly accessible without `docker volume inspect`.
  - `GRAPHDB_HOST`/`GRAPHDB_USER`/`GRAPHDB_PASS`/`GRAPHDB_DBNAME`/
    `GRAPHDB_HISTORY` are replaced by `VIRTUOSO_HOST`/`VIRTUOSO_USER`/
    `VIRTUOSO_PASS`/`VIRTUOSO_HISTORY_HOST` (no dbname concept needed -
    each Virtuoso instance's endpoint is a distinct host:port instead).
  - New `lib/virtuoso_update_client.rb` (`CBGP::VirtuosoUpdateClient`):
    Virtuoso's SPARQL Update endpoint (`/sparql-auth`) requires HTTP
    Digest auth and rejects Basic outright (confirmed live; no
    `virtuoso.ini` setting in this build offers a way around it), and the
    `sparql-client` gem has no Digest support - this class covers exactly
    the write path with a small Digest handshake, exposing the same
    `#update`/`#insert_data` shape `DATABASE_UPDATE`/
    `HISTORY_DATABASE_UPDATE` already had. Reads are untouched: plain
    `SPARQL::Client` against Virtuoso's unauthenticated `/sparql` endpoint,
    same as before.
  - Added `net-http-digest_auth` as a dependency.
  - Dropped the `onto:` (Ontotext/GraphDB) SPARQL prefix, declared in every
    query but never actually used in any query body.
- `docs/source/installation.md`/`configuration.md` rewritten for the
  Virtuoso setup (no repository-creation step needed at all now - each
  container already is a store). `docker-compose-graphdb.yml` kept as a
  reference/rollback point for the retired GraphDB setup, not maintained
  going forward. `docs/source/backup_and_migration.md` still describes the
  old GraphDB backup procedure - flagged prominently as stale pending a
  Virtuoso-specific rewrite, rather than left looking authoritative.

## [0.15.0] - 2026-08-17
### Added
- `publication_cbgp_authors` ontology field: an ORCID cross-reference to
  `member` (mirrors `project_pi_orcid`'s `references`/`references-via`/
  `references-label` shape), so publications can finally identify which
  authors are CBGP personnel the same way projects identify their PI.
- `lib/doi_registration_agency.rb`: resolves a DOI's registration agency
  (DataCite/Crossref/etc.) via `doi.org/doiRA/`, ported (not taken on as a
  gem dependency) from `fair_champion_harvester`'s
  `DOI.resolve_doi_to_registration_agency`, used by Community-FAIR-Tests.
- `lib/crossref_parser.rb`: a direct `api.crossref.org` parser, so
  Crossref-registered DOIs no longer have to go via OpenAIRE's aggregation.
- `lib/personnel_matcher.rb`: matches a publication's parsed authors against
  existing `member` records - by exact ORCID, or otherwise by an exact,
  accent-insensitive given+family name match - and records confirmed
  matches' ORCIDs on `publication_cbgp_authors`. Deliberately exact-only,
  never fuzzy: a false positive would misattribute an outside co-author's
  identity to a CBGP member, which is worse than an occasional missed match.
### Changed
- `lib/loaders.rb`'s DOI loader now resolves the registration agency first
  and dispatches straight to `datacite_parser`/`crossref_parser`, falling
  back to `openaire_parser` only when the agency is unknown or the
  preferred parser comes back empty - instead of always trying DataCite
  first and blindly retrying on any error.
### Fixed
- `datacite_parser`/`openaire_parser` parsed each author's ORCID and then
  discarded it, keeping only the bare name string - the ORCID is now
  returned alongside the dataset so it can feed personnel matching.
- `datacite_parser`'s HTTP retry loop retried up to 5 times immediately
  with no backoff on *any* `StandardError`, including permanent failures
  like a bad DOI; capped at 2 attempts.
- `openaire_parser` shadowed its own `doi:` parameter with a re-extraction
  loop that unconditionally raised `TypeError` on real OpenAIRE responses
  (`Array#[]` called with a String key) - removed; the already-known input
  DOI is used directly, like `datacite_parser`/`crossref_parser` already do.
- `openaire_parser`'s `journal`/`title` extraction was missing the `.first`
  its sibling parsers use, so it stored literal `["Journal of Things"]`-style
  bracketed strings instead of the plain value.
### Removed
- `lib/params_parsers.rb`: dead code left over from before the
  `Dataset`/ontology-driven refactor - referenced a `CBGP::Publication`/
  `CBGP::Publication::Author` class pair that no longer exists, and ontology
  field IDs (`newpub2_*`) that only exist in a `_BACKUP2` ontology snapshot,
  not the live one. Nothing in the app called any method in this file.

## [0.14.1] - 2026-07-30
### Added
- A live, working example of `local:has-defaults` in the ontology:
  `project_test_default_field`, a disposable sandbox field (visible, not
  hidden this time) that pre-fills with different text on the Research
  vs. Personnel Project forms. `local:has-defaults` lost its only real
  example when `project_category` was removed in 0.13.0, leaving the
  mechanism entirely undemonstrated in the ontology.
### Fixed
- `docs/source/data_model.md`'s "Worked example" section covered
  `local:requires-field` and `local:has-formulas` but had **zero**
  example of `local:has-defaults` itself, despite that being the section
  the surrounding prose introduced - flagged directly by the user.
  Rewritten (English + Spanish) to walk through all three per-form
  mechanisms with accurate, distinct real fields for each. Also fixed a
  subtler inaccuracy caught in the same pass: the old `has-formulas`
  example queried `project_annual_income` as if it were the calculated
  field, when it's actually the *input* to the real calculated field
  (`project_cbgp_overheads`).

## [0.14.0] - 2026-07-30
### Changed
- Reworked the add/edit form layout to be significantly more compact.
  Root causes fixed rather than papered over:
  - `.question-label`'s left-aligned, zero-margin styling was scoped only
    to the Publications form; every other form's labels fell through to a
    generic centered `H1-H4` rule and the browser's default `<h4>` margin,
    compounding with `.field-row`'s own spacing into rows roughly 3x taller
    than intended. Un-scoped so every form gets the same compact treatment.
  - `_section.erb`/`_questionnaire.erb` padded every section and the end
    of the whole form with seven stacked `<br>` tags - removed; row
    spacing already comes from `.field-row` itself.
  - Removed a dead jsTree CDN theme stylesheet loaded on every page for a
    library nothing in this app actually uses (the tree-select widget is
    fully hand-rolled) - also removed an empty leftover `<style>` block.
### Fixed
- **Data loss bug**: `_textfield.erb`/`_field.erb`/`_smallfield.erb` (the
  widgets behind `honorific_title`, `project_application_reference`,
  `project_call_for_proposal`, `project_end_date_extension`,
  `project_partner_institutions`) rendered an always-empty box regardless
  of the field's actual stored value. Saving *any* edit to a record with
  one of these fields already filled in silently wiped it, since the
  blank-looking box submitted as blank. Fixed by actually displaying the
  current value; the field now correctly round-trips through an edit.
  Found live, root-caused, and fixed in the same session.
- `honorific_title` was mistakenly declared `Multiple`-cardinality in the
  ontology (CBGP-Ontology) even though the widget only ever supported one
  value - corrected to `Single`, matching actual behavior.

## [0.13.1] - 2026-07-29
### Added
- `docs/source/data_model.md` (English + Spanish): a new architecture-
  reference page explaining the two-layer shape every record actually has
  on disk (graph-level metadata - `dcterms:created`/`dcterms:modified`/
  `dcterms:type` - versus the SIO reified-attribute content inside the
  named graph itself), how both connect back to the ontology's Forms/
  Sections/Questions/Answers classes, and worked SPARQL examples for
  writing a raw query against the triple store directly - including the
  non-obvious two-hop indirection `local:has-formulas` and
  `local:has-defaults` both use (Form → an intermediate node → the actual
  field), contrasted with `local:requires-field`'s direct link. Linked
  from [Philosophy & Design](philosophy.md) and the main table of
  contents.

## [0.13.0] - 2026-07-29
### Added
- Every record, on every form, now automatically gets `dcterms:type
  <form-class-uri>` written onto its graph at save time
  (`write_dataset_to_db_query`), stamped from the true form (not the
  shared dbname) - a real Dublin Core term ("the nature or genre of the
  resource"), in the same default-graph provenance slot as the existing
  `dcterms:created`/`dcterms:modified` triples. Display label resolves for
  free from the form class's own existing bilingual `rdfs:label` - no new
  answer-block or ontology configuration needed for this to work on any
  current or future form.
### Removed
- `project_category`, the hand-declared hidden discriminator field
  (shipped in 0.11.0) distinguishing Research vs Personnel Project
  records, is gone - it was deployment-specific and only ever needed as a
  form discriminator, a need the new universal `dcterms:type` stamp
  covers generically for every form, not just these two. Its question
  class, answer-block, both answers, and both `local:has-defaults` nodes
  were removed from the ontology; existing sandbox records were migrated
  by a one-off backfill utility (`utilities/backfill_dcterms_type.rb`).
### Fixed
- The calculated field's live-preview JavaScript only ever worked when a
  calculated field happened to render (by `local:question-order`) after
  every field it depends on - otherwise its dependency-listener setup ran
  before the dependency's own input existed in the DOM and silently never
  attached. Fixed by deferring listener attachment to `DOMContentLoaded`.
- `HiddenField` questions (e.g. the now-removed `project_category`) still
  rendered a label and an empty row on the add/edit form. Now fully
  suppressed in add/edit mode; search mode is unaffected (still the
  filterable dropdown added in 0.12.0).
- Found while investigating the above: `local:has-defaults` is only ever
  applied to a brand-new record (via `new_with_defaults`) - never
  re-applied on edit, so a record that started without a default-derived
  value keeps missing it forever, even across edits. No code change (the
  new `dcterms:type` stamp is unconditional on every write and isn't
  affected by this), but worth documenting as a general gotcha for any
  future use of `local:has-defaults`.

## [0.12.0] - 2026-07-28
### Added
- **Calculated fields**: a form can now declare that one of its fields is
  computed automatically from other field values, rather than typed in by
  the user, via a new `local:has-formulas` ontology branch (Dentaku
  expressions - a safe, sandboxed expression evaluator, not Ruby `eval`).
  Like `local:has-defaults`/`local:requires-field`, this is declared
  per-form: the same shared field can be calculated differently on two
  different forms, or not calculated at all on a form that doesn't declare
  a formula for it.
  - Computation is server-side and authoritative, always run at save time
    from that submission's other field values - nothing a user could type
    or tamper with in a calculated field's own widget (which carries no
    `name` attribute at all) ever reaches the database.
  - **Dependency chains are supported**: one calculated field's formula can
    reference another calculated field's result (e.g. a percentage
    calculated *of* another percentage, rather than of a raw input
    field), resolved automatically via a bounded fixed-point iteration -
    no need to declare fields in dependency order.
  - The widget (`_calculated.erb`) shows a greyed-out, read-only box with
    the formula displayed underneath in plain text, plus a live
    (non-authoritative) preview that recomputes as dependency fields
    change and cascades correctly through a dependency chain.
  - Demonstrated on the Research/Personnel Project forms' `project_overheads`
    ("UPM overheads") / `project_cbgp_overheads` fields (a real two-step
    chain), plus a disposable `project_test_*` sandbox chain for manual
    testing - all percentages are explicitly-marked placeholders pending
    real confirmation from CBGP/UPM administration.
  - Documented (English + Spanish) in the Admin Guide's new "Calculated
    fields" section, including the per-form declaration requirement for
    ontology editors.
### Fixed
- `GET /cbgp/search-dataset/:database` 500'd for any form containing a
  `HiddenField`-widget question (e.g. `project_category`, shipped in
  0.11.0) because no `_search_hiddenfield.erb` partial existed. Added one:
  since a HiddenField is still a genuine controlled-vocabulary field even
  though it's invisible on the add/edit form, search mode now renders it
  as an ordinary dropdown, letting records be filtered by that value.

## [0.11.0] - 2026-07-28
### Added
- Support for multiple ontology **Forms sharing one dbname/graph table**:
  Research Project (`cbgp:project`) and Personnel Project
  (`cbgp:personnel_project`) are now two distinct forms over the same
  `project` table, each showing only its own relevant subset of the shared
  question classes. The Personnel Project field list is a placeholder for
  now, pending curation from the Admin team - this feature exists precisely
  so that curation can happen entirely in the ontology, with no code changes
  required, once they decide what they actually need.
- **Per-form default answers**: a form can now declare a default value for
  one of its fields via a new `local:has-defaults` branch pointing at
  `pre-populated-answer` nodes (`local:default-for-field` +
  `local:default-value`), so the same shared question class can default
  differently depending on which form is used. Used to build a hidden,
  multilingual `project_category` discriminator field (defaults to
  "Research Project" / "Personnel Project" depending on which form created
  the record), so records can be queried by project type without exposing
  the field to the user.
- **Per-form required fields**: a form can now mark one of its fields
  mandatory via a new `local:requires-field` annotation, direct from the
  form class to the question class (no reification needed, unlike
  defaults, since "required" carries no value of its own). Enforced
  server-side before anything is written to the database, reusing the
  existing friendly-error/`ValidationError` machinery, and surfaced to
  users as a bold red asterisk next to the field label on the form.
- `HiddenField`, an existing but previously-unused ontology widget type, is
  now exercised for the first time by the `project_category` field above.
### Fixed
- `GET /cbgp/dataset/:database` (and the equivalent user-facing route) built
  the add/edit questionnaire from the record's shared dbname instead of its
  specific form class, so two forms sharing one dbname would incorrectly
  both render whichever form's fields happened to match the dbname string.
  The admin `POST /cbgp/validate-dataset/:database` route had the same bug
  on the validation-error redisplay path. Both are fixed by threading the
  true form class through as a hidden `form_class` field on submission,
  since the URL alone only ever carries the shared dbname.
- Added `code10`, `consejo`, `genero`, and `cluster` to the members XML
  export (`xmlmembers.erb`), which were missing from the exported fields.

## [0.10.0] - 2026-07-09
### Added
- Full bilingual (English/Spanish) end-user documentation site, built from
  scratch with Sphinx + MyST + sphinx-intl, hosted on Read the Docs
  (`docs/source/`): Philosophy & Design (the ontology-driven/metaprogrammed
  architecture, its novelty relative to Rails/Django scaffolding, CEDAR,
  VIVO, Wikibase, and SHACL+DASH), Installation, Configuration, a five-page
  Admin Guide (data entry, history & snapshots, search & queries, cross-
  references, exports), a User Guide, and a Time Travel / API guide covering
  the history query endpoints shipped in 0.9.0 with real worked examples.
  Every page ships with a complete Spanish translation via `.po` catalogs
  under `docs/source/locale/es/`.
- `docs/source/backup_and_migration.md` (EN+ES): what actually needs backing
  up (only the `cbgp-graphdb` Docker volume and `.env` — everything else is
  reproducible), a self-alerting nightly backup script that captures both a
  native GraphDB backup and a vendor-neutral N-Quads dump of every
  repository (portable to any RDF store, not just GraphDB) and emails an
  alert on failure using the application's own `NOTIFY_*` SMTP settings,
  disaster-recovery restore, and full server-migration steps.
- `.env.example` — a safe, checked-in placeholder template for every `.env`
  variable the application reads, previously undocumented in the repo.
### Fixed
- `docker-compose.yml` was missing several `.env` variables
  (`configuration.rb` aborts startup without them: `NOTIFY_PW`,
  `CBGP_USERS`, `CBGP_SECRET`, `NOTIFY_TO`, `NOTIFY_UN`, `GRAPHDB_DBNAME`,
  `GRAPHDB_HISTORY`) and had a malformed `CBGP_KB` value with a stray
  trailing `#"`. Found while writing the installation documentation, since
  following it as written would otherwise have failed.

## [0.9.0] - 2026-07-09
### Added
- SCD Type 2 history query layer ("time machine"), built on the recording
  mechanism shipped in 0.7.0: `lib/history_queries.rb` provides schema-agnostic
  primitives (never assume a past snapshot's shape matches today's ontology)
  composed into two queries — a record's complete version history resolved by
  an identifying field (e.g. a member's full history by ORCiD, from creation
  to now), and a facet/date-range filtered search across every record of a
  type that's durable across deletions (a deleted record still contributes
  via its last known snapshot, with an optional numeric field summed across
  the matches). Every result is a real `RDF::Repository` (each contributing
  snapshot kept in its own named graph, so same-named fields across different
  versions never collide) served as JSON-LD or TriG.
- Three new read-only API endpoints exposing the above over HTTP, so any
  language/tool can call them directly (not just this app's own views):
  `POST /cbgp/query-history/:database` (duplicates `query-dataset`'s request
  shape — arbitrary facet/date-range params, optional `sum_field` — against
  history instead of current state), `GET /cbgp/history/:database/:questionclass/:value`
  (one record's timeline), and `GET /cbgp/facets/:form_type` (exposes the
  field/controlled-vocabulary metadata already used to render forms, for
  building external query UIs without scraping HTML).
- `utilities/time_machine.rb` CLI (`history`/`funding` subcommands) as a
  quick way to exercise the above without the web app.
### Fixed
- `escape_for_literal` (used to sanitize every field value before writing it
  into a SPARQL string literal) never actually escaped backslashes — its
  `gsub('\\', '\\\\')` was silently a no-op (gsub re-interprets backslash
  sequences in a *string* replacement, so the "doubled" backslash collapsed
  back to a single one). A value containing a literal backslash could produce
  a malformed SPARQL literal and fail to save. Fixed with the block form of
  `gsub`, which isn't subject to that re-interpretation.
### Testing
- New `spec/lib/history_queries_spec.rb` (50 examples) and
  `spec/lib/escape_for_literal_spec.rb` (6 examples, including a real
  round-trip through `RDF::Turtle::Reader`) — full suite now 128 examples.

## [0.8.2] - 2026-07-09
### Fixed
- The 0.8.1 test-count badge never actually worked: it was a shields.io
  "endpoint" badge, which requires shields.io's servers to anonymously fetch
  `badges/tests.json` from this repo - impossible for a private repo (the
  fetch 404s for anyone who isn't an authenticated viewer, which is exactly
  who shields.io is). Replaced with a shields.io *static* badge, where the
  count is baked directly into the badge's own image URL instead of being
  fetched from anywhere, so it renders the same regardless of repo
  visibility. CI now rewrites that URL directly in `README.md` (and
  `badges/tests.json` is gone).

## [0.8.1] - 2026-07-09
### Added
- Second README badge showing the actual RSpec pass count (e.g. "72
  passing"), not just a generic pass/fail indicator. CI parses the RSpec
  JSON formatter's summary counts after each run on the default branch and
  commits a small `badges/tests.json` (shields.io "endpoint" format), which
  the README badge reads via `img.shields.io/endpoint`. Turns red with an
  "X/Y passing" message instead of green if any examples fail.

## [0.8.0] - 2026-07-09
### Added
- GitHub Actions CI (`.github/workflows/rspec.yml`) runs the RSpec suite on
  every push and pull request; status badge added to the README.
- RSpec regression coverage asserting every free-text search field emits an
  accent-insensitive filter, and that all six monetary project fields stay
  tagged `currency`.
### Fixed
- Accent-insensitive search had stopped matching accented values (e.g.
  searching "Maria" found none of the many accented "María" records) for
  most fields, including member name/surname. It was gated per field on an
  `ACCENT_SENSITIVE_LABELS` allowlist keyed on the ontology's human-readable
  label text, which had drifted out of sync three ways: `member_name`/
  `member_surnames` were never added; label rewording silently broke
  exact-string matches already in the list (`"affiliation"` vs. the live
  `"Affiliations"`, `"partner institutions"` vs. the live `"Partner
  institutions (acronym and country)"`); and the list was English-only, so
  it silently stopped applying under the Spanish UI too. Accent-insensitive
  matching is now unconditional for every free-text/dropdown search field,
  so there's no longer a label list to fall out of sync.
- `project_overheads` was left tagged as a plain string field instead of
  `currency` (unlike its five sibling monetary fields), so it silently
  skipped locale-aware validation, display formatting, and search
  normalization.
### Changed
- The RSpec suite's ontology source (`spec/spec_helper.rb`) now prefers a
  sibling `../CBGP-Ontology` checkout, then a live fetch from
  `https://w3id.org/CBGP-App`, before falling back to the committed
  `spec/fixtures/cbgp-application-ontology.owl` snapshot. The
  previously-frozen-only fixture is exactly what let the
  `project_overheads` mistagging above go undetected by tests.

## [0.7.0] - 2026-07-07
### Added
- SCD Type 2 history tracking (recording layer only — query/reporting layer
  and UI are designed but not yet built; see `.claude/plans/enumerated-zooming-sedgewick.md`).
  Every edit or delete of a record now snapshots its full prior state into a
  separate, dedicated GraphDB repository (`kbhistory`, new `GRAPHDB_HISTORY`/
  `HISTORY_USER`/`HISTORY_PASS` config) before the current-state graph is
  dropped/rewritten. Current-state data and behavior are completely
  unchanged — snapshots are annotated at the graph level (nanopub/PROV
  style: `prov:generatedAtTime`, `prov:invalidatedAtTime`,
  `local:history-reason`, `local:history-detail`) rather than mixed into the
  record's own data, and include a heuristic human-readable summary of what
  changed (e.g. "Total funding: 15,000.00 → 20,000.00").
- Fixed a pre-existing bug found while building the above: `dcterms:created`
  was silently lost after a record's first edit (an edit's cleanup deleted
  it and nothing rewrote it) — it's now preserved across edits.

## [0.6.0] - 2026-07-06
### Added
- Currency field type: a new `currency` ontology widget/object-class that
  stores amounts in a canonical decimal form and displays/parses them in the
  current UI language's number convention (e.g. `1,234.56` in English,
  `1.234,56` in Spanish). Applied to Project total funding.
- Mouseover help: field labels show a tooltip sourced from the ontology's
  `rdfs:comment`, when the ontology provides one, via the same bilingual
  mechanism already used for labels.
- Email notifications to admins whenever a User submits a UserFacing form
  (e.g. a new Project application), listing whichever fields were actually
  filled in. SMTP settings (host, port, TLS, auth, from address, recipients)
  are now configured via `.env` instead of hardcoded, and `NOTIFY_TO` accepts
  a comma-separated list of recipients.
- Friendly form-validation errors: an invalid field value (e.g. a bad
  currency amount) now redisplays the form with a clear error banner and the
  user's original input intact, instead of crashing with a raw exception
  page — including on the public User-facing form.
- RSpec test suite, fully offline (a frozen local snapshot of the ontology,
  no live GraphDB dependency), covering currency parsing/formatting, form
  validation-error handling, and controlled-vocabulary label resolution.
- Submit button duplicated at both top and bottom of the search and
  bulk-publication-upload forms, matching the existing add/edit forms.
### Fixed
- Multi-word accent-insensitive search (e.g. a title search containing a
  space) no longer crashes with a SPARQL lexical error.
- Search results (both the on-screen table and the Excel/TSV export) now
  show the proper language-aware label for controlled-vocabulary fields
  (select/radio/tree-selector) instead of the raw internal ontology class ID.
- `coerce_value` no longer mutates its `klass` argument in place (was
  crashing with `FrozenError` on frozen string input).
- `GET /cbgp/refresh` now actually refreshes: it previously only reloaded
  the in-memory ontology but left the per-form-type field caches stale, so
  ontology edits (e.g. marking another field as currency) silently didn't
  take effect until the whole app process was restarted.
- Fixed a crash (`NoMethodError` on `nil.capitalize`) when a User's project
  submission failed validation: the user-facing validate route never set
  `@database`, which only mattered once a validation error started
  re-rendering the form instead of the thank-you page.
- Fixed the User project form redisplaying with the *full Admin field set*
  after a validation error, instead of the restricted set of fields Users
  are actually meant to see/fill in. The route only ever had the dbname
  (e.g. `"project"`) available from the URL, not the restricted UserFacing
  questionnaire code (e.g. `"userproject"`) — a pre-existing ambiguity that
  never mattered while a failed submission just crashed, but silently built
  the wrong (Admin) questionnaire once redisplay started working. The
  correct form code is now carried through via a hidden field.
- Fixed currency validation silently accepting malformed amounts (e.g.
  `"2,00.0000"` was misread as `200.00`) by blindly stripping whatever
  character looked like a thousands separator and handing the rest to a
  float parser. Amounts are now checked against the actual expected shape
  (proper 3-digit grouping, at most 2 decimal digits) before being accepted,
  in both English and Spanish conventions.

## [0.5.0] - 2026-04-23
### Added
- Foreign-key cross-reference typeahead: fields can now search-by-label on
  another form and store a different field's value (e.g. type a member's
  surname, store their ORCiD).
- Typeahead extended to work on plain (non cross-reference) fields too.
### Removed
- Bulk delete capability (removed in favor of more deliberate per-record
  deletion after the foreign-key work made bulk deletes riskier).

## [0.4.0] - 2026-02-23 to 2026-03-05
### Added
- XML export endpoints (`/cbgp/active-members`, `/cbgp/active-emails`) feeding
  an external pipeline.
- Dataset purge utility/script.
### Fixed
- Query fixes uncovered while building the exports.

## [0.3.0] - 2026-02-02 to 2026-02-08
### Added
- Bulk loader for member/personnel records.
- Multi-instance tree-selector widget (works with more than one tree selector
  per questionnaire).
### Changed
- Performance optimization: batched SPARQL queries instead of per-record
  round-trips.
- Pinned Ruby to 3.2.4 for deployment compatibility.

## [0.2.0] - 2025-12-29 to 2025-12-30
### Added
- Bulk delete capability for search results (explicit commit: "version
  0.2.0.with bulk delete").
### Fixed
- Various bug fixes; tree display now works together with search.

## [0.0.7] - 2025-12-19 to 2025-12-29
### Added
- Public/user-facing forms distinct from the admin interface; role-based
  (admin vs. user) access control.
- Bulk publication loader with duplicate detection based on existing external
  identifiers (DOIs).
### Changed
- Refactored permanent identifiers and named-graph handling so edits reuse
  the existing graph URI instead of creating duplicates.
- Search results can now be edited directly and downloaded to Excel.

## [0.0.6] - 2025-09-30 to 2025-10-27
### Added
- Tree-selector (hierarchical) widget for controlled vocabularies.
- Search-dataset forms (query by field, paginated results).
- STATUS, FPI, partner-institution, and call-for-proposal fields.
### Fixed
- Multi-value ("Multiple" cardinality) field handling across load/search/save.

## [0.0.5] - 2025-08-15 to 2025-09-15
### Added
- Staff/personnel database and its ontology-driven form.
- Countries controlled-vocabulary list.
- Spanish translation; multilingual (en/es) rendering throughout.
- All three databases (staff, project, publication) rendering end-to-end for
  the first time.

## [0.0.4] - 2025-05-07 to 2025-05-27
### Added
- Full DataCite/OpenAIRE citation lookup and preformatted citation box.
### Changed
- Dockerized the app.
- More resilient DataCite API calls; basic date sanity checks; fixed SASS
  (Compass) stylesheet compilation.
- Docker image tagged `v0.0.3` at this point.

## [0.0.2] - 2025-01-27 to 2025-03-19
### Added
- First ontology-driven database portal: forms, fields, and widgets generated
  at runtime from the OWL knowledgebase instead of being hand-coded.
- Read/write to the triple store (SPARQL) with round-trip record editing.
- Author/affiliation list widgets for publications.
- Semantic data models (drawio diagrams) for staff, project, and publications.

## [0.0.1] - 2024-12-20 to 2025-01-08
### Added
- Initial commit; first exploratory Project and Staff data models.
- Raw HTML form prototypes and CSV-based data capture, pre-ontology.

[Unreleased]: https://github.com/CBGP-UPM-CSIC-PUBLIC/CBGP-Databases/compare/v0.9.0...HEAD
[0.9.0]: https://github.com/CBGP-UPM-CSIC-PUBLIC/CBGP-Databases/compare/v0.8.2...v0.9.0
[0.8.2]: https://github.com/CBGP-UPM-CSIC-PUBLIC/CBGP-Databases/compare/v0.8.1...v0.8.2
[0.8.1]: https://github.com/CBGP-UPM-CSIC-PUBLIC/CBGP-Databases/compare/v0.8.0...v0.8.1
[0.8.0]: https://github.com/CBGP-UPM-CSIC-PUBLIC/CBGP-Databases/compare/v0.7.0...v0.8.0
[0.7.0]: https://github.com/CBGP-UPM-CSIC-PUBLIC/CBGP-Databases/compare/v0.6.0...v0.7.0
[0.6.0]: https://github.com/CBGP-UPM-CSIC-PUBLIC/CBGP-Databases/compare/v0.5.0...v0.6.0
[0.5.0]: https://github.com/CBGP-UPM-CSIC-PUBLIC/CBGP-Databases/commits/main
