# Glossary

Each word below has **one** meaning, and the forms, the ontology, the code
and this documentation use it only in that meaning. If a page seems to use
one of these words differently, that is a mistake in the page: please
report it.

## Identifiers

| Word | What it means | Where you meet it |
|---|---|---|
| **record key** | The code the system generates for a record when it is first saved, such as `34c37c2f-e6ec-49ca-97d7-aab18e432f9a`. It is part of the record's web address and never changes, even when every value in the record does. Nobody types it, and it means nothing outside this database. | The address of a record's page (`/cbgp/dataset/member/<record key>`); the first column of an export; `record_key` in the code and in the AI agent's tools. In the stored data it sits on a node named `#primary_id` (an older name, kept because every stored record uses it). |
| **institute internal code** | A code the institute itself gives to a person or a project. | The CBGP ID of a person; the internal code of a project (`project_internal_code`). |
| **CBGP ID** | The institute internal code of a person: a whole number, given automatically when an Alta request is sent or a member is added (`local:auto-increment-field`). | `member_cbgp_id` |
| **external identifier** | An identifier given by someone outside the institute: a DNI, NIE or passport number, an ORCID, a DOI, a funder's code for a project. | `member_dni_nie_pas`, `member_orcid`, `publication_doi`, `project_external_code` |
| **is-primary-id field** | A field marked `local:is-primary-id true` in the ontology. Its value says which record is which: when a record is saved (no two records may share it) and when a request is accepted (the request's value finds the record to change). It can hold an external identifier (the DNI/NIE/passport for members, the DOI for publications) or an institute internal code (the internal code for projects). | `local:is-primary-id` |

The record key and the is-primary-id field are different things. The
record key is the system's own name for a record; the is-primary-id field
holds a value people know, such as a DNI. A record keeps its record key
when its DNI is corrected.

## Requests

| Word | What it means | Where you meet it |
|---|---|---|
| **request** | A record submitted on a user-facing form (Alta, Cambio, Baja) that asks for a change to another record. It is kept in its own storage, and changes nothing until an administrator accepts it. | `local:changes-records-of` names the form whose records it changes. |
| **Accept** | An administrator's decision to carry out a request. Its values are copied into the changed record, which is saved as a new version; its previous version stays in the history. | The buttons **Accept: change this Member record** and **Accept: create a new Member record**; `local:accept-may-create-record` says whether accepting may create a record. |
| **Reject** | An administrator's decision not to carry out a request. The request is kept, marked Rejected, and nothing else changes. | The **Reject** button. |
| **changed record** | The record that accepting a request created or changed. For an Alta it is usually created; for a Cambio or a Baja it is changed. Its record key is written on the request. | `local:request-changed-record-field`; on the member requests, the hidden field *Record key of the member record this request created or changed*. |
| **request status** | Where a request stands: **Pending**, **Accepted** or **Rejected**. This is the request's own status. It is not the member's status, which also has a value called Pending. | `local:request-status-field`; each answer carries `local:request-state` ("pending", "accepted" or "rejected"). |
| **value set on accept** | A fixed value written into the changed record when a request is accepted, on top of the values copied from the request. Accepting an Alta sets the member's status to Pending; accepting a Baja sets it to Historical. | `local:has-values-set-on-accept`, `local:set-on-accept-field`, `local:set-on-accept-value` |

See [Request Forms](request_forms.md) for how these fit together, and
[Staff Requests](admin/staff_requests.md) for the personnel office's
step-by-step guide.
