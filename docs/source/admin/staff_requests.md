# Staff Requests: the Personnel Office's Guide

This page is for the personnel office: the people who receive staff
requests (someone joining, a change of category or group, someone leaving)
and accept them into the member list, or reject them. It describes what each person sees on
screen, step by step, first from the side of whoever sends the request and
then from yours. No technical knowledge is needed.

## In short

1. Someone at the Centre fills in one of three forms on the User side:
   **Staff: new hire (Alta)**, **Staff: change of category or group**
   (Cambio) or **Staff: leaving (Baja)**.
2. You receive an email with a link to the request, and the request appears
   under **Pending requests** on your dashboard.
3. You open the request, check it, and correct it if needed (then save).
4. You **accept** it (which creates or changes a member's record), or
   **reject** it.
5. For a new person: when they actually start, you set their status to
   **Active**. That sends the email for their ID-card photo.

A request on its own never changes the member list. Nothing happens to a
member until you accept the request.

## Opening a request

Open a request from the link in the email, or from **Pending requests** on
the dashboard (the section appears, with a count, whenever requests are
waiting). It opens as an ordinary edit page with a **Request** panel at the
top. The panel shows:

- the request's status: **Pending**, **Accepted** or **Rejected** (the
  request's own status, not the member's);
- whether a member already has the request's **DNI/NIE/PAS**, with a link
  to open that member;
- the buttons to accept or reject the request.

Below the panel are the request's fields, which you can correct. Accepting
uses the request **as last saved**, so if you correct anything (a mistyped
DNI, a wrong date), save the request first (the **Save** button at the top or the bottom
of the form), and then accept it. The panel says so beside the Accept button.

The DNI/NIE/PAS is how a request is matched to a member. Names are shown
to help you, but they are never used to find anyone, because two people can
share a name.

## A new person joins (Alta)

**The sender** fills in the new person's name, surname(s), DNI/NIE/PAS,
category, research group and start date (all required), and optionally
their expected end date, contact details and notes on their funding. The
**CBGP ID** field is greyed out, with the note "Assigned automatically when
the form is sent": the number is given when the form is sent.

**You:**

1. Open the request. Its CBGP ID is already shown (greyed out: it cannot be
   changed on the request).
2. Check the details. Correct and save if needed.
3. If no member has this DNI/NIE/PAS, the panel offers **Accept: create a
   new Member record**. Press it. The new member is created with the status
   **Pending** and the request's CBGP ID, and the member's page opens.
4. If a member already has this DNI/NIE/PAS, see
   [When the DNI/NIE/PAS matches a member, or does not](#staff-requests-matching)
   below.
5. When the person actually starts, open the member, set **Status** to
   **Active**, and save. That sends the photo email (see
   [Making a member Active](#staff-requests-active)).

## A change of category or group (Cambio)

*The Cambio form is switched off for now* (its form category in the ontology
is `Disabled`): a change can concern only part of a person's time, for
example 30%, and the form cannot say so, so accepting a Cambio would change
the whole record. The rest of this section describes how it works when it is
switched back on.

**The sender** fills in the person's name, surname(s) and DNI/NIE/PAS,
**what changes** (the category or the group), and **the date the change
takes effect**, plus the new category or the new group. Fields that do not
change are left blank.

**You:** open the request. The panel shows the member who has this
DNI/NIE/PAS, with **Accept: change this Member record**. Press it. The member's category
or group changes, and a new version of the member is saved. The previous
version stays in the member's [history](history_and_snapshots.md), and the
history entry's note records what changed and the date it takes effect. A
field left blank in the request leaves the member's value as it was.

## Someone leaves (Baja)

**The sender** fills in the person's name, surname(s) and DNI/NIE/PAS, the
end date, and optionally the reason and other remarks.

**You:** open the request and press **Accept: change this Member record**.
The member's status becomes **Historical** and the end date is filled in; the reason goes
into the history note. The member is not deleted: their record and its
history stay.

## Rejecting a request

Press **Reject** in the panel. The request is kept, marked **Rejected**,
and nothing else changes. A rejected Alta request keeps its CBGP ID, and
that number is not given to anyone else (see [The CBGP ID](#staff-requests-cbgp-id)).

A request can be accepted or rejected only once. After that the panel shows
its status, and for an accepted request a link to the member record it
created or changed.

(staff-requests-matching)=
## When the DNI/NIE/PAS matches a member, or does not

This is the case to read carefully. The panel compares the request's
DNI/NIE/PAS with every member's, exactly, and says one of the following.

**Before you press Accept: create a new Member record, search the member
list by surname.
Someone coming back may have a different document number from last time:
often a passport then, and an NIE now.** If you find them, open their
member record, change its DNI/NIE/PAS to the new number, save, and open the
request again: it now offers **Accept: change this Member record**.
Pressing **Accept: create a new Member record** instead gives the same
person a second record and a second CBGP ID. On paper that hardly mattered; here, one person must have one
record, or their history is split in two.

| The panel says | What it means | What to do |
|---|---|---|
| **Accept: create a new Member record** (Alta only) | No member has this DNI/NIE/PAS: a new person. | Check that the DNI/NIE/PAS is typed correctly, and **search the member list by surname** (see above). A typo or a new document number would create a second record for someone who is already in the list. Then press the button. |
| **No Member record has this DNI/NIE/PAS** (Cambio or Baja) | The number is mistyped, or the person is not in the member list. | Search the member list by surname. If you find the person, correct the DNI/NIE/PAS on the request, save, and accept it. If they are really not in the list, add them first (on the Member form), then accept the request. Otherwise, reject it. |
| **This request's DNI/NIE/PAS is already on a Member record in the database**, with one member and **Accept: change this Member record** | For a Cambio or a Baja: the normal case. For an Alta: this person is already in the member list. | Open the member to check it is the same person. For an Alta, this is usually someone **coming back**: press **Accept: change this Member record**. The member keeps the CBGP ID they already had, their details are updated from the request, and their status becomes **Pending**. If the request was simply sent twice, reject the copy. |
| **Several Member records have this DNI/NIE/PAS, which should not happen** | The member list has duplicates of one person. | Open each one, and accept the request as a change to the right one. Then ask the database administrator to merge the duplicates. |
| **This request has no DNI/NIE/PAS** | The DNI/NIE/PAS was removed from the request. | Type it in, save, and accept it. |

For an Alta request whose person already exists, **Accept: create a new
Member record** is not offered, and the application refuses it ("a Member
record already has this DNI/NIE/PAS: accept the request as a change to that
record"). So the member list never gets a
second record for one DNI/NIE/PAS from a request.

The same rule protects the **Member** form itself. If you add a member by
hand with a DNI/NIE/PAS that another member already has, nothing is saved:
the page says that another record already has that value, with a link,
**Open the existing record**. Open that member and edit it instead. (If it
really is a different person, check the number.)

(staff-requests-active)=
## Making a member Active

A member created from an Alta request starts as **Pending**: they are in
the database, but are not counted as active staff. When the person has
actually started:

1. Open the member.
2. Set **Status** to **Active**.
3. Save.

Saving that change sends an email to the person who arranges ID-card
photos. It contains the member's name, surname(s), research group and CBGP
ID, and a link to the member. Only the change to Active sends it: saving the
member again later sends nothing.

(staff-requests-alta-sheet)=
## Printing the Alta and Baja sheets for signature

Every member's page has a **Print:** line at the top, with two links:
**Alta sheet (for signature)** and **Baja sheet (for signature)**. They are
always there, whatever the member's status: print a sheet whenever you need
it.

1. Open the member.
2. Click the sheet you need. It opens in a new tab, filled with the
   member's details.
3. Print it, or save it and sign it in a PDF reader such as Adobe Acrobat.
   The member and their PI sign it, and you file it as the official copy.

The details on the sheet cannot be changed. If one is wrong, correct the
member's record, save, and print the sheet again. The application does not
keep the sheets it prints.

A sheet prints what is saved in the member's record, not what is on your
screen: if you have just changed something, save it first, then print.

The Baja sheet shows the end date only once it is in the member's record:
accepting the Baja request puts it there, or you can enter it yourself and
save. The member's status makes no difference. The reason for leaving is
in the Baja request, not in the member's record, so the sheet leaves a
space to write it by hand.

Changes (of category, group or funding) have no sheet for now.

If the link says **Template not available**, the sheet's template has not
been copied to the server yet: ask whoever looks after the server (see
[Printable documents](../configuration.md#printable-documents)).

(staff-requests-cbgp-id)=
## The CBGP ID

- **An Alta request gets its CBGP ID when it is sent.** It is the highest
  CBGP ID ever used, plus one. Accepting the request gives the new member
  that number.
- **Someone coming back keeps the CBGP ID they already had.** The request's
  own number is then not used.
- **A number is never given out twice.** A rejected or deleted request
  keeps its number, so the numbers have occasional gaps. A gap means a
  request was rejected or deleted, or was for someone who already had a
  number. Whoever uses the CBGP IDs (for ID cards, for instance) can rely on
  each number belonging to one person only, but not on the numbers being
  consecutive.
- **Nobody types a CBGP ID.** It is greyed out on the Member form too. A
  member you add there directly gets the next number when you save, and an
  existing member keeps theirs.
