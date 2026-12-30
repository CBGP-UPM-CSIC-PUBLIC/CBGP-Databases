# Data Entry

This page covers adding and editing records as an administrator — Projects,
Members, and Publications all work the same way, since (per
[Philosophy & Design](../philosophy.md)) the same generic form-rendering
code drives every one of them, reading whatever the ontology currently
says a given record type looks like.

## Logging in and finding the dashboard

After logging in with an admin account (see
[Configuration](../configuration.md) for how accounts are set up), the
dashboard lists every record type this instance manages. Each one leads to
the same three actions: add a new record, search/edit existing ones (see
[Search & Queries](search_and_queries.md)), or — reached from a search
result, not from the dashboard directly — edit or delete one specific
record.

```{note}
Screenshot needed: `docs/source/_static/screenshots/admin-dashboard.png`
— the admin dashboard showing the list of record types.
```

![Admin dashboard](../_static/screenshots/admin-dashboard.png)
*The admin dashboard.*

## The form itself

Every field on an add/edit form, in the order it appears, its label, and
what kind of input it accepts, comes straight from the ontology at the
moment the page loads — nothing on this page is specific to Projects,
Members, or Publications; it applies equally to any record type this
instance is configured to manage, including ones that don't exist yet at
the time this is being read. A few field types show up repeatedly:

- **Plain text** — a single line or a larger text box, for anything without
  a more specific type below.
- **Date** — a date picker, with a **Today** button beside it that fills in
  today's date. What is saved is that date, never the word "today": a record
  saved on 7 October holds 2026-10-07 for good, and does not change
  tomorrow. (Searching is different: see
  [Search & Queries](search_and_queries.md#date-fields).)
- **Currency** — a monetary amount, typed and displayed in whichever
  number format matches the current language (e.g. `1,234.56` in English,
  `1.234,56` in Spanish) — see
  [Search & Queries](search_and_queries.md#currency-fields) for how this
  also affects searching, and [Exports](exports.md) for how it appears in
  a downloaded spreadsheet.
- **Dropdown / radio buttons** — a fixed list of choices defined in the
  ontology, shown in whichever language is currently selected.
  A hierarchical variant of this (a expandable tree rather than a flat
  list) is used for a few fields where the choices are naturally organized
  in categories.
- **Cross-reference lookup** — search another record type by a
  human-readable label (e.g. a person's surname) and store a different,
  more stable value behind the scenes (e.g. their ORCID). This has its own
  page: [Cross-References](cross_references.md).

Some fields accept more than one value (for example, a publication can
have several authors) — those show up as a repeatable group of inputs
rather than a single one, with a way to add another entry.

```{note}
Screenshot needed: `docs/source/_static/screenshots/admin-add-form.png`
— an add/edit form showing a mix of field types (text, dropdown, currency,
a cross-reference lookup).
```

![Add/edit form](../_static/screenshots/admin-add-form.png)
*An add/edit form, showing several different field types.*

## Required fields and validation

Some fields must be filled in before a record can be saved (the ontology
marks which ones); trying to save without them, or with a value that
doesn't make sense for that field's type (an unparseable currency amount,
for instance), doesn't lose any work — the form reappears with a clear
banner listing every problem found, and everything already typed is still
there to fix and resubmit. Nothing is written to the database until every
field passes.

Since several record types can share the same underlying field (Research
Project and Personnel Project both use a "Title" field, for example), a
field being required is a property of the **form**, not of the field
itself — Title might be required on one form and optional, or absent
entirely, on another that happens to reuse it. Required fields are shown
with a red asterisk next to their label so this is visible before you
submit, not only after.

(required-when)=
### Required only once something else is true

A few fields are not always required, but become required when *another*
field has a particular answer. The start and end dates of a project are the
example: a project that is only a proposal has no dates yet, so they are
required only once its **Funding status** is *Awarded*. They have no red
asterisk, since they are not always required; instead a small grey note
beside the field says when — "Required when Funding status is Awarded".

Saving an Awarded project with a date missing is refused in the usual way
(see above), naming the condition: "End date is required when Funding
status is Awarded". The same project with its status left at *Proposed*,
*Rejected* or *Withdrawn* saves without dates. As with any required field,
this is checked on the server when you save, not only on the page.

**For the ontology editor:** like the other per-form rules, this is
declared on the **form**, with a small rule node that names the field, the
field whose answer decides, and the answer(s) that make it required — see
[Data Model](../data_model.md#conditional-requirements).
The ontology checker (`check_ontology.rb`) reports a rule that is missing
a part or that names a class that doesn't exist, which would otherwise
quietly never apply.

(identifier-taken)=
### An identifier that already belongs to another record

Some fields identify a record: a member's DNI/NIE/PAS or ORCID, a
publication's DOI (the ontology marks them). Saving a new record, or an
edit, with an identifier that **another** record already has is refused:
nothing is saved, and the message names the value and gives a link, **Open
the existing record**. If it is the same person or thing, open that record
and make the change there; if it is not, check the value you typed.

An edit is only refused for a value it would *newly* share. Records that
already share a value (a placeholder such as `XXXXXXXX`, say) can still be
edited.

This applies to the administrators' forms only. A member's submission
through a user-facing form is never refused for this reason, and is never
attached to the existing record: it is saved as a record of its own, for
an administrator to deal with (see [Curating a project submitted by a
member](#curating-a-project-submitted-by-a-member) and [Member
requests](#member-requests)). A member is therefore never told that a
record exists.

## Calculated fields

A few fields aren't typed in at all — they're computed automatically from
other fields on the same form, at the moment you save. These are shown
greyed out, marked "(calculated automatically)", with the formula that
produced them displayed underneath in plain text (e.g.
`european_private_research_project_total_funding * 0.25`) so it's never a mystery where the number
came from. A live preview updates as you fill in the fields it depends on,
but that preview is only a convenience — the number that actually gets
saved is always recalculated on the server at the moment you submit,
**never** whatever happened to be showing on screen. That also means
there's no way to type over a calculated field's value, even by accident.

```{note}
Screenshot needed: `docs/source/_static/screenshots/admin-calculated-field.png`
— a form showing a calculated field's greyed-out box, its formula text,
and the plain (non-calculated) fields it depends on.
```

![Calculated field](../_static/screenshots/admin-calculated-field.png)
*A calculated field, showing its formula and a live preview.*

Occasionally one calculated field is itself used in another calculated
field's formula (for example, an institutional overhead percentage
calculated from the total award, and then a second overhead calculated as
a percentage *of that first overhead*, rather than of the total award
directly). This works automatically — you don't need to fill anything in
a particular order, and the calculation resolves correctly regardless.

**For the ontology editor:** like required fields, a calculated field's
formula is declared per **form**, not on the shared field itself — the
same field can be calculated differently on two different forms, or not
calculated at all on a form that doesn't declare a formula for it. This
means that if a calculated field is reused on a new form, that form needs
its *own* formula declaration too — nothing carries over automatically
from wherever else the field is used, even if the formula you want happens
to be identical. It can feel repetitive to declare the same formula twice
for two forms that want the same calculation, but this is deliberate: the
alternative (a formula living on the shared field) would make it
impossible for two forms to ever calculate that field differently, which
is the entire reason this exists as a per-form declaration in the first
place. See `local:has-formulas` in the ontology file for the exact
mechanism.

```{note}
Screenshot needed: `docs/source/_static/screenshots/admin-validation-error.png`
— a form redisplayed after a validation error, showing the error banner.
```

![Validation error banner](../_static/screenshots/admin-validation-error.png)
*A friendly validation-error banner after an invalid submission.*

## Web address (URL) fields

Some fields hold a web address rather than free text — the **Application
URL** on a project is the link to the call or application page itself (for a
European Commission call, the topic page on the Funding & Tenders portal),
not just its identifier such as `HORIZON-CL5-2027-07-D3-26`. These fields
only accept a complete address starting with `http://` or `https://`; an
identifier on its own, or an address without the `https://`, is refused with
a message saying so, and nothing is guessed or filled in for you.
Paste the whole link, including everything after the `?`.

Once saved, the address shows as a clickable link in search results, and
beside the field when you edit the record (**open ↗**), opening in a new
tab. The application only checks that what was entered *is* a web address,
not that it goes to the right place: if a link turns out to be wrong,
follow it, then edit the record and enter the correct one.

(project-forms)=
## The project forms

Projects come in five kinds, each with its own form, and a sixth, smaller
form that members fill in themselves (see [User Guide](../user_guide.md)).
The kind is chosen by *which form you use*, and is what the **Record type**
column in a search shows ([Search & Queries](search_and_queries.md#reading-the-results)).

- **European Commission Research Projects**, **National and Regional
  Research Projects**, **Programa Propio Research Projects** and **Private
  Research Projects** record a research project and its funding. They share
  the call for proposals, the funding institution and type, a main co-PI and
  whether the project is an extension, and differ in the money fields that
  depend on the funder (overheads, direct costs, yearly amounts).
- **Personnel Project** is a different thing: a grant that pays for **one
  person's contract** (a fellowship, for instance) rather than a research
  project. Its **Beneficiary** is the member whose contract it funds, and —
  as the field help says — its start and end dates are that member's
  contract dates. It also records the funding entity, whether it is a
  research fellowship, and its annual income and overheads.

What every project form has in common:

- **Title**, **Internal code**, **Application URL** and **Funding status**
  (*Proposed*, *Awarded*, *Rejected* or *Withdrawn*; a new record starts as
  *Proposed*).
- **PI** — the principal investigator, chosen with the same lookup as any
  other [cross-reference](cross_references.md) (search by surname, the
  member's DNI/NIE/PAS is stored). Several can be given. It is the same
  field on every kind of project, including Personnel Projects, where it is
  the PI responsible for the beneficiary.
- **Affiliation** (UPM or CSIC), **Center approval**, and a **Total
  funding** field (each kind has its own, because what it includes differs).
- **Start date** and **End date**, required only once the project is
  Awarded (see [above](#required-when)).

Every kind except Programa Propio also has **Comments**, free text for
anything that doesn't fit elsewhere. A member's note with their submission is
kept there and stays on the record when it is curated (curating as Programa
Propio lists the note among the values that will not be kept).

The fields of each form are set in the ontology, so this list can change
without any change to the application; the form itself is always the
up-to-date version.

People are linked to a project only through these member lookups — the PI
(and, on the research kinds, a co-PI), the beneficiary of a Personnel
Project — and through [funding commitments](#funding-commitments-splitting-a-persons-salary-across-projects).
A project has no person field of its own beyond those.

## Funding commitments: splitting a person's salary across projects

A researcher can be paid by several projects at once — say 50% from one,
30% from another and 20% from a third. That split isn't stored on the
member or on any of the projects; it has a record of its own, the
**Funding Commitment**, with one record per member-and-project pair:

- **Member** and **Project** — both are [cross-reference
  fields](cross_references.md): search by surname or project title, and
  the member's DNI/NIE/PAS and the project's internal code are what get
  stored.
- **Percentage of salary cost** — the share of this person's salary cost
  charged to the project, from 0 to 100. Decimals are fine (`33.3`, or
  `33,3` with the Spanish interface).
- **Start date**, and an **End date** that you leave blank while the
  allocation is current.
- **Notes**, optional.

A Personnel Project (a grant that pays for one person) gets its own
commitment record too, at 100% — the beneficiary field on the project
says *who*, the commitment says *how much of their salary, and when*.

**To change a split, don't edit the old record.** Close it by giving it
an end date, then add a new commitment with the new percentage and a
start date. For example, if the 30% project ends on 30 June and the first
one rises to 80% from 1 July: put `30 June` as the end date of the 30%
and 50% records, and add one new 80% record starting `1 July`. This keeps
a dated ledger of who was funded by what, and when — the normal
[history](history_and_snapshots.md) would only tell you when somebody
*typed in* a change, not when it took effect.

Open any member's record and, under the form, a **Funding commitments**
list shows all of their commitments (ended ones greyed out) with the total
of the ones that apply today. Open a project and the same list shows the
staff funded by it. If a member's active commitments don't add up to 100%
a warning appears above the list. **This is only a warning**: nothing is
blocked, and it will naturally appear halfway through entering a split
(70% entered so far, 30% still to go) and disappear once the total is
right. It does not appear at all for a member with no active commitments,
since someone not funded from projects is not a mistake.

## Editing and deleting an existing record

Editing an existing record starts from a search result (see
[Search & Queries](search_and_queries.md)), not from the dashboard —
opening one loads the same kind of form, pre-filled with that record's
current values. Deleting a record is available from the same place.
**Both editing and deleting are worth understanding before using them
routinely**: neither one actually destroys data — see
[History & Snapshots](history_and_snapshots.md) for what really happens
and why that matters.

**A record always opens under the form that wrote it.** Opening a record
from a list that mixes several kinds — an all-types search, say — takes you
to the edit page of *its own* kind, with that kind's fields, whatever form
the link named. Otherwise you would be shown the fields of every kind
together, and saving could mark the record as the wrong kind. (The one
exception is curating a member's submission, described next.)

**After you save.** If you opened the record from a search, saving takes you
back to those results with a "Record saved." notice, so the next record is
one click away. Otherwise — a new record, or one you reached some other way —
the saved record opens at its **own web address**
(`/cbgp/dataset/<form>/<record key>`, where the record key is the
permanent code the system gives every record: see the [Glossary](../glossary.md)), with the same notice. That address can
be bookmarked or shared and opens the same record every time, and pressing
refresh just reloads it instead of submitting the form again. (If a save is
refused because something is missing or invalid, the form is shown again
with the problems marked; nothing has been saved yet, so it has no address
of its own.)

(curating-a-submission)=
## Curating a project submitted by a member

A member who has applied for a project tells the administrators through the
smaller, user-facing project form ([User Guide](../user_guide.md)). The
administrators are emailed with what was submitted and a link; following it
opens the record as an ordinary edit page, but under the smaller form,
showing exactly what the member entered. Two things are missing at that
point: the member doesn't say what **kind** of project it is, and, until it
is awarded, there are no dates. This is how you fill both in.

Above the submitted data, administrators see a panel: *"This record was
submitted through a simplified form and has not been classified yet. Review
what was entered below, then curate it as:"*, followed by one link per kind
of project. **Read what was entered first** — it is what tells you which kind
it is — then choose.

```{note}
Screenshot needed: `docs/source/_static/screenshots/admin-curate-panel.png`
— the panel above a submitted project, with the five kind links.
```

![The curate-as panel](../_static/screenshots/admin-curate-panel.png)
*The panel shown above a record that is still on the smaller form.*

Choosing a kind opens **the same record** under that kind's form. A banner
says *"Curating this submitted record as …. Nothing changes until you
save."*, with a link back to the submitted view; the fields that form shares
with the submission are already filled in. If the member entered anything
that the chosen form has **no field for**, it is listed in a warning — those
values will not be kept when you save (the earlier version stays in the
history). Fill in what the new form still needs and save.

Saving makes the record an ordinary record of that kind: it has the same
record key as before, a new **Record type**, and from now on is found by
searches for that kind and opens under that form. Because it is saved as
Proposed, it needs no dates yet ([above](#required-when)). The version the
member submitted is not lost — it is kept as a snapshot like any other
earlier version ([History & Snapshots](history_and_snapshots.md)).

A few limits worth knowing:

- Only **administrators** see the panel, and only on records still on a
  user-facing form. Once a record is on a full form its kind is fixed and the
  panel no longer appears.
- There is no built-in way yet to move an already-classified record to a
  different kind. If one was classified wrongly, add it again under the right
  form and delete the wrong one; the deletion is kept in the history.
- Nothing about this is specific to projects: it works for any record type
  that has both a user-facing form and full forms stored together.

(member-requests)=
## Member requests: joining, changing, leaving

Members ask to join the institute, change their details, or leave through
three small request forms (**Alta**, **Cambio**, **Baja**). A request is
saved as a record of its own; it does **not** change the member list until
an administrator accepts it. When requests are waiting, the dashboard shows
a **Pending requests** section with a count. Each request opens as an
ordinary edit page with a **Request** panel above it, which says whether a
member already has the request's DNI/NIE/PAS (with a link to open that
record) and offers the buttons to accept or to reject it. Accepting uses the
request as last saved, so a mistake in it can be corrected and saved first.

- **Accepting** an Alta creates the member, with the status *Pending*;
  accepting a Cambio or a Baja changes the existing member that has the
  request's DNI/NIE/PAS (never matched by name).
  Fields left blank in the request do not change anything. The change is
  recorded in the member's [history](history_and_snapshots.md), with the
  request's extra details (such as the date the change takes effect) in
  the history note.
- **Rejecting** keeps the request, marked as rejected, and changes nothing
  else. A request that has been accepted or rejected cannot be accepted
  again.

### The CBGP ID is assigned when an Alta request is sent

Every Alta request is given the next **CBGP ID** the moment it is sent: the
highest CBGP ID ever stored, plus one. The person filling in the form sees
the field greyed out, with a note that the number is assigned on sending;
an administrator who opens the request sees the number, also read-only.
Correcting and saving the request keeps the number. Accepting the request
gives the new member that number, so a new member has their CBGP ID from
the start (it is in the photo email; see below).

Two cases are worth knowing:

- **Someone coming back.** If the Alta request is accepted as a change to a
  member who already exists, the member **keeps the CBGP ID they already had**. The
  request's own number is not used.
- **Gaps in the numbering.** A number is never given out twice. A request
  that is rejected keeps its number, and so does one that is deleted (the
  history keeps it). The next request gets the next number anyway, so the
  sequence of CBGP IDs has an occasional gap. That is expected: it means a
  request was rejected, deleted, or was for someone who already had a
  number. Anyone who uses the CBGP IDs (for ID cards, for instance) can rely
  on each number belonging to one person only, not on the numbers being
  consecutive.

The CBGP ID is never typed, on any form. On the admin **Member** form it is
read-only too: a member added there directly gets the next number when the
record is first saved, and an existing member keeps theirs. A member who has
no CBGP ID yet (some past members do) gets the next number the first time
their record is saved. The numbers of people who joined before this existed
were loaded from the institute's records, not typed.

### Making a member Active sends the photo email

A member created from an Alta request starts as **Pending**. When the person
has actually started, open the member, set **Status** to **Active** and save.
Saving that change emails the person who arranges ID-card photos, with the
member's name, surname(s), research group and CBGP ID. Only the change to
Active sends the email: saving the member again later sends nothing. Who
receives it is part of the server's configuration
([Configuration](../configuration.md#activity-triggers)).

A step-by-step guide to all of this, written for the personnel office, is
on its own page: [Staff requests: the personnel office's guide](staff_requests.md).

How the three forms are set up, and how another institute can build its
own, is on a page of its own: [Request forms](../request_forms.md).
