# Workflows

What happens after a member sends one of the three forms members fill in:
**Staff: new hire (Alta)**, **Staff: leaving (Baja)** and **Project
Application**. The first part is an overview for administrative staff; the
second gives the same routes step by step, for technical staff, with the
ontology construct behind each step.

## Overview for administrative staff

```{figure} _static/workflows/overview.svg
:alt: The three routes. Alta and Baja go through the same four stops (submit, requests database, email notification to the personnel office, accept or reject); an accepted Alta leaves the member Pending until the status is set to Active by hand, which sends the photo email; an accepted Baja makes the member Historical. A Project Application goes to the projects database, the Projects Office is emailed, and it is curated as one of five kinds of project.
:width: 100%

Read each line from left to right. A black bar is a stop that the Alta and
the Baja share. The Project Application has no Accept or Reject: the Projects
Office files it as the right kind of project. Click the map to see it full
size.
```

- **Every Alta is automatically assigned its CBGP ID as soon as it is
  submitted,** before anyone has looked at it.
- **Accepting an Alta makes the new member Pending, *not* Active.** When the
  person is ready, the personnel office changes the status to Active, and only
  then is the ID-card photo email sent. Accepting does not send any email.
- **Accepting a Baja makes the member Historical.**
- **A rejected request is kept, not deleted.** It stays in the requests
  database, marked Rejected, and never reaches the member list. Its CBGP ID is
  not given to anyone else.
- **A Project Application is not accepted or rejected.** The Projects Office
  opens it, chooses the kind of project under *Curate it as*, and saves it.
  Whether the project was awarded is recorded later, in its status.

How to accept or reject a request is in [Staff Requests](admin/staff_requests.md).

## Details for technical staff

Each route step by step. Beside each step is the ontology construct that
causes it: the code has nothing specific to these forms, it only reads these
constructs. How to declare a request form is in [Request Forms](request_forms.md);
the words *record key*, *changed record* and *value set on accept* are in the
[Glossary](glossary.md).

### Staff: new hire (Alta)

1. **Member: opens *Staff: new hire (Alta)* from the user dashboard.** A user
   login sees only the forms meant for members.
   - Ontology: `cbgp:memberrequest_alta local:form-category "UserFacing"`
2. **Member: fills in the fields.** Name, surname(s), DNI/NIE/PAS, start date,
   category and research group are required. A missing one redisplays the form
   with a banner, and nothing is saved until all are filled in.
   - Ontology: `local:has-fields memberrequest-alta-fields`; six
     `local:requires-field`
3. **Submit. System: saves it as a request, not as a member.** The request goes
   to the requests database, separate from the member list, with status
   Pending. The CBGP ID is assigned now: the highest number ever stored for it,
   in the current and the history store, plus one, so a number is never reused.
   - Ontology: `local:dbname "memberrequest"`;
     `local:has-defaults memberrequest_status_default` (`request_status_pending`);
     `local:request-status-field memberrequest_status`;
     `local:auto-increment-field member_cbgp_id`
4. **System: email notification to the personnel office.** The subject is
   *New request: Staff: new hire (Alta)*; the body has a link to the request and
   no personal data. The address is set on the server, never in the public
   ontology.
   - Ontology: `local:has-triggers member_new_submission_trigger`, with
     `local:trigger-recipient-key "new_member_reviewer"`. Server:
     `TRIGGER_RECIPIENTS` gives the address for the key.
5. **Personnel office: opens the request** from the email link or from
   *Pending requests* on the dashboard. The panel looks for a member record
   with the same DNI/NIE/PAS (never by name); the form below the panel shows
   the request, which can be corrected and saved. Then one of:
   - *No member has that DNI/NIE/PAS:* **Accept: create a new Member record**
     creates the member from the request, with the CBGP ID assigned at
     submission. Ontology: `local:accept-may-create-record true`.
   - *A member already has it (someone coming back):* **Accept: change this
     Member record** updates that member from the request. The member keeps
     their old CBGP ID, so the request's new number goes unused. Ontology:
     `local:changes-records-of cbgp:member`, matched on the member form's
     `local:is-primary-id` field, `member_dni_nie_pas`.
   - *Either case:* **Reject** sets the request's status to Rejected. The
     request is kept, no member record is touched, and its CBGP ID is used up.
6. **Accept. System: writes the member record; the member's status is
   Pending.** Every field filled in on the request is copied onto the member
   record; blank request fields leave the member's values alone. The request
   becomes Accepted and records the member's record key. The history note reads
   *Changed by accepting the request Staff: new hire (Alta)*. No email is sent:
   Pending has no trigger.
   - Ontology: `local:has-values-set-on-accept memberrequest_alta_sets_pending`
     (`local:set-on-accept-field member_status`,
     `local:set-on-accept-value pending`);
     `local:request-changed-record-field memberrequest_changed_record`
7. **Personnel office: prints the Alta PDF for signatures** from the member
   record's *Print:* line. It shows whatever is saved in the record.
   - Ontology: `cbgp:member local:has-documents member_alta_sheet`
     (`local:document-template "hoja_alta.pdf"`)
8. **Personnel office, by hand: sets the member's status to Active.** The system
   never does this itself: an administrator edits the member record and saves.
   - Ontology: none; an ordinary edit of `member_status`.
9. **System: email notification to whoever schedules ID-card photos,** with the
   CBGP ID, name, surname(s) and research group.
   - Ontology: on the answer `cbgp:active`,
     `local:has-triggers member_active_photo_trigger`, with
     `local:trigger-recipient-key "photo_id_scheduler"` and four
     `local:trigger-includes-field`

### Staff: leaving (Baja)

It can only change an existing member record, never create one.

1. **Member: opens *Staff: leaving (Baja)* and fills it in.** Name, surname(s),
   DNI/NIE/PAS and end date are required.
   - Ontology: `local:form-category "UserFacing"`;
     `local:has-fields memberrequest-baja-fields`; four `local:requires-field`
2. **Submit. System: saves it as a request, status Pending,** in the same
   requests database as the Alta. No number is assigned.
   - Ontology: `local:dbname "memberrequest"`;
     `local:has-defaults memberrequest_status_default`; no
     `local:auto-increment-field`
3. **System: email notification to the personnel office,** by the same trigger
   as the Alta.
   - Ontology: `local:has-triggers member_new_submission_trigger`
4. **Personnel office: opens the request.** The panel looks for the member with
   the same DNI/NIE/PAS. Then one of:
   - *A member has it:* **Accept: change this Member record** copies the
     request's values (the end date and the rest) onto the member record, and
     the member becomes Historical. Ontology:
     `local:has-values-set-on-accept memberrequest_baja_sets_historical`.
   - *No member has it:* there is no Accept button; correct the DNI/NIE/PAS on
     the request, save, then accept. Ontology:
     `local:accept-may-create-record false`.
   - *Either case:* **Reject** sets the request's status to Rejected; it is
     kept, and the member is untouched.
5. **Accept. Personnel office: prints the Baja PDF for signatures.** The request
   becomes Accepted and records the member's record key. The Baja PDF shows the
   end date now that it is in the member record; the reason for leaving is
   written on it by hand. No email is sent: Historical has no trigger.
   - Ontology: `local:request-changed-record-field memberrequest_changed_record`;
     `cbgp:member local:has-documents member_baja_sheet`

### Project Application

It is not a request: there is no requests database, no status Pending, and no
Accept or Reject.

1. **Member: opens *Project Application* and fills it in:** title, call,
   application URL, PI and co-PI, funding, status and comments. The application
   URL and the PI's NIE are required.
   - Ontology: `cbgp:userproject local:form-category "UserFacing"`;
     `local:has-fields user-project-fields`; two `local:requires-field`
2. **Submit. System: saves it straight into the projects database,** beside the
   curated projects, stamped as a Project Application record. It is not a
   request, so it is not in the dashboard's *Pending requests* list.
   - Ontology: `local:dbname "project"`; no `local:request-status-field`, no
     `local:changes-records-of`; the record's `dcterms:type` is
     `cbgp:userproject`
3. **System: email notification to the Projects Office.** The subject is *New
   project application:* and the title; the body carries the fields the
   Projects Office needs, and a link to the record.
   - Ontology: `local:has-triggers userproject_new_submission_trigger`, with
     `local:trigger-recipient-key "new_project_reviewer"` and nine
     `local:trigger-includes-field`
4. **Projects Office: opens the record and chooses under *Curate it as*** one of
   the five project forms that share the projects database: European,
   National/regional, Personnel, Private, and Programa propio.
   - Ontology: the forms with `local:form-category "Core"` and the same
     `local:dbname "project"`
5. **Save. Projects Office: completes it under the chosen form and saves.** The
   record keeps its record key and is now typed as the chosen form. A warning
   lists any values the chosen form has no field for; the earlier version stays
   in the history. The institute internal code must not already be on another
   project. The outcome (Proposed, Awarded, Rejected, Withdrawn) is recorded in
   the project's status.
   - Ontology: `dcterms:type` becomes the chosen form; `project_internal_code`
     is the `local:is-primary-id` field; the chosen form's `local:has-defaults`
     and `local:has-conditional-requirements` apply

The Cambio request form (`memberrequest_cambio`) exists but is switched off
(`local:form-category "Disabled"`), so it is not shown here.
