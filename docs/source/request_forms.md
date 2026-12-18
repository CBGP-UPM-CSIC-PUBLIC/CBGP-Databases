# Request Forms

Some changes should not be made by the person who asks for them. A new
member's details, a change of research group, a departure: staff ask, and
the personnel office checks and applies. A **request form** supports exactly
that. Someone fills in a user-facing form, the submission is kept as a
*request*, and an administrator later **applies** it to the record it is about,
creates that record from it, or rejects it.

Nothing in the application knows what a request is *about*. A form becomes a
request form because the ontology says so, with a handful of annotations on
the form class. This page shows the Centre's own use first (the member
requests: Alta, Cambio and Baja), then the same recipe in general terms, for
anyone who wants something similar but not identical.

## What happens, step by step

1. **Someone submits the request form.** The submission is saved as a record
   of the request form, in the request form's own storage (`local:dbname`),
   never in the target's. Submitting a request never changes the record it is
   about. If the form declares triggers, they fire as for any user-facing
   submission (at the Centre: an email to the personnel office).
2. **An administrator opens the request.** The request's page shows a panel
   with its state (Pending, Applied or Rejected) and the target records that
   share one of its **identifiers**, compared exactly. The identifiers are the
   target form's `local:is-primary-id` fields; names are never compared,
   because two people can share a name. The dashboard lists every request
   still pending.
3. **The administrator applies it, or rejects it.**
   - *Apply to an existing record*: offered only for a record that shares an
     identifier with the request.
   - *Create a new record*: offered only when no record shares one, and only
     if the form allows it.
   - *Reject*: the request is kept, marked Rejected, and the target is not
     touched.
4. **Applying** copies every request field that the target form also has
   onto the target record, then writes the form's fixed values (for example,
   "the member's status becomes Historical"), and saves the target as a
   **new version**. Its previous version goes to the history database, as
   with any edit (see [History & Snapshots](admin/history_and_snapshots.md)).
   Request fields the target has no field for, such as the date a change
   takes effect, are written into that history entry's note. The request
   then records that it was applied, and to which record.

A request is applied **as it was last saved**. An administrator who needs to
correct it (a mistyped DNI, say) edits and saves the request first, then
applies it.

## Worked example: the member requests

The Centre has three request forms. All three are stored together under one
dbname, `memberrequest`, and all three apply to the member form:

| Form | What it asks | May create a member? | Fixed value on apply |
|---|---|---|---|
| Staff: new hire (Alta) | Add a person | Yes | Status becomes **Pending** |
| Staff: change of category or group (Cambio) | Change an existing member | No | none |
| Staff: leaving (Baja) | Remove a member | No | Status becomes **Historical** |

This is the Baja form, abridged to the parts that make it a request form:

```turtle
cbgp:memberrequest_baja
    rdfs:subClassOf             cbgp:forms ;
    local:dbname                "memberrequest" ;
    local:form-category         "UserFacing" ;
    local:has-fields            cbgp:memberrequest-baja-fields ;

    local:applies-to            cbgp:member ;                         # the target form
    local:apply-may-create      false ;                               # only existing members
    local:request-status-field  cbgp:memberrequest_status ;           # where the state is kept
    local:request-target-field  cbgp:memberrequest_applied_to ;       # which member it went to
    local:has-apply-settings    cbgp:memberrequest_baja_sets_historical ;
    local:has-defaults          cbgp:memberrequest_status_default ;   # new requests start Pending
    local:has-triggers          cbgp:member_new_submission_trigger .  # tell the personnel office
```

**Its fields** are the member form's own fields: `member_name`,
`member_surnames`, `member_dni_nie_pas` (the member form's identifier) and
`member_end_date`, made members of the Baja field group with
`rdfs:subClassOf`. Because they are the *same* question classes as the
member form's, applying the request knows where each value goes; there is no
mapping to maintain. One field belongs to the request alone:
`memberrequest_baja_reason`. The member form has no place for it, so it ends
up in the history note.

**The state** is an ordinary fixed-list field, hidden from the person
filling in the form (`local:widget-type cbgp:HiddenField`). Each of its
answers says which state it stands for with `local:request-state`, one of
three fixed words:

```turtle
cbgp:request_status_pending   rdfs:subClassOf cbgp:request_status ; local:request-state "pending" .
cbgp:request_status_applied   rdfs:subClassOf cbgp:request_status ; local:request-state "applied" .
cbgp:request_status_rejected  rdfs:subClassOf cbgp:request_status ; local:request-state "rejected" .
```

The answers' labels ("Pending", "Pendiente"...) are free to change; the
three words are what the application reads.

**The fixed value** is one node per field, like a default
(see [Data Model](data_model.md)):

```turtle
cbgp:memberrequest_baja_sets_historical
    rdfs:subClassOf        cbgp:apply-setting ;
    local:apply-sets-field cbgp:member_status ;
    local:apply-sets-value cbgp:historical .      # an answer of member_status
```

**The Cambio form** shows two more things. Its `memberrequest_change_kind`
field ("what changes: category or group") uses
[conditional requirements](data_model.md) to make the new category, or the
new group, required depending on the answer. Its
`memberrequest_effective_date` ("the date the change takes effect") is a
request-only field: it stays on the request, and is written into the member's
history note when the request is applied. For example: *"Applied from the
request Staff: change of category or group · What changes: Category · Date
the change takes effect: 2027-03-01"*. A Cambio request leaves blank the
fields that are not changing, and **a blank request field leaves the
member's value alone**.

**The Alta form** is the only one allowed to create a member, and it creates
the member as **Pending**: the person exists in the database from then on,
but is not counted as active staff until the personnel office makes them
Active.

The Alta form also **numbers** the request: it declares

```turtle
cbgp:memberrequest_alta  local:numbers-field  cbgp:member_cbgp_id .
```

so a new Alta request is given the next CBGP ID (the highest one ever
stored, plus one) when it is sent, and keeps it from then on. The person
filling in the form sees the field read-only, with a note that the number is
assigned on sending. Applying the request gives the new member that number.
When an Alta request is applied to a member who already exists (someone
coming back), the member keeps the CBGP ID they already have, and the
request's number goes unused. The admin Member form numbers the same field
(`cbgp:member local:numbers-field cbgp:member_cbgp_id`), so a member added
there directly gets the next number too, and nobody types a CBGP ID.

## The general recipe

To let people *ask* for a change to the records of some form (the **target
form**) instead of making it themselves:

1. **Give requests their own storage.** Declare one or more request forms
   with a `local:dbname` that no other form uses. Several request forms may
   share it, as the three member requests do. Make them `UserFacing` so they
   appear on the user dashboard.
2. **Point each one at the target** with `local:applies-to`, and decide with
   `local:apply-may-create` whether applying may create a new target record
   (default: no).
3. **Reuse the target's fields.** Put the target form's own question classes
   into the request form's field group. Include **at least one of the
   target's identifier fields** (`local:is-primary-id`): it is how the
   request is matched to a record. A request without one can only create a
   record, never update one.
4. **Add the two hidden fields every request form needs** (request forms
   that share a storage can share them, as the member requests do):
   - a **status** field (fixed list, `HiddenField`), named by
     `local:request-status-field`, whose answers carry `local:request-state`
     `"pending"`, `"applied"` and `"rejected"` (all three are needed);
   - a **target** field (free text, `HiddenField`), named by
     `local:request-target-field`, where the application writes the id of the
     record the request was applied to.

   Give the status field a default of the pending answer with
   `local:has-defaults` (a request with no status at all also counts as
   pending).
5. **Optionally:**
   - fixed values to write on apply, as `cbgp:apply-setting` nodes listed
     with `local:has-apply-settings`;
   - request-only fields for anything the target has no place for (they go
     into the history note);
   - `local:requires-field`, conditional requirements and triggers, exactly
     as on any form;
   - `local:numbers-field`, to give each new request the next number in a
     field, as the Alta form does with the CBGP ID (this works on any
     form, not only on request forms).

Before publishing, run `check_ontology.rb`: it reports a request form whose
parts are missing or do not fit together (a status field without all three
states, a fixed value for a field the target does not have, a request with
no identifier in common with its target, and so on). Then refresh the
ontology (`/cbgp/refresh`). The request panel, the actions and the dashboard
list appear for the new forms without any code change.

Here is the same recipe for a different kind of record: a seed bank whose
curators ask for an accession's storage location to be changed. The names
are **illustrative**, not taken from a real ontology:

```turtle
cbgp:accession_move_request
    rdfs:subClassOf             cbgp:forms ;
    local:dbname                "accessionrequest" ;
    local:form-category         "UserFacing" ;
    local:has-fields            cbgp:accession-move-request-fields ;
    local:applies-to            cbgp:accession ;
    local:apply-may-create      false ;
    local:request-status-field  cbgp:accessionrequest_status ;
    local:request-target-field  cbgp:accessionrequest_applied_to ;
    local:has-defaults          cbgp:accessionrequest_status_default .

# The accession form's own fields, reused: the identifier, and what changes.
cbgp:accession_number    rdfs:subClassOf cbgp:accession-move-request-fields .   # is-primary-id on the accession form
cbgp:accession_location  rdfs:subClassOf cbgp:accession-move-request-fields .
# Request-only: kept on the request, written into the accession's history note.
cbgp:accessionrequest_reason  rdfs:subClassOf cbgp:accession-move-request-fields .
```

plus the status field with its three answers, the target field and the
default node, written as in the member example.

## Things to know

- **Matching uses identifiers only**, compared exactly. A request whose
  identifier matches nothing can only create a record (if allowed); one that
  matches can only be applied to the records it matches.
- **A request is applied once.** An applied or rejected request cannot be
  applied again.
- **Blank request fields change nothing.** A request therefore cannot empty
  a field of the target record; an administrator does that by editing the
  record.
- **A field that holds several values** (multiple cardinality) is replaced
  by the request's values, not added to.
- **Fixed values are written last**, so they win over a value copied from
  the request for the same field.
- **Numbers are never reused.** A numbered field counts from the highest
  value in both the current and the history database. A request that is
  rejected, or deleted, keeps its number, so the next request gets a new
  one and the sequence has a gap. Numbers stay unique; they are not
  always consecutive.
- **Triggers:** the request form's own triggers fire when the request is
  submitted. Applying it fires only the target's *answer* triggers (for
  example, an email sent when a status changes), as an administrator's edit
  would; it does not fire the target form's submission triggers.
- **The namespace:** the application reads every form, field and answer
  from the namespace set in `ONTOLOGY_NAMESPACE` (see
  [Configuration](configuration.md#ontology-namespace-and-graph-names)),
  so an institution with its own ontology uses its own namespace.
