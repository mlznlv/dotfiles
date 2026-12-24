# Decision log

This log records choices made during the work because an issue or a requirement
did not cover the case. It keeps the reason, so nobody has to guess it or decide
the same question again.

## How the log differs from the ADRs

A durable or cross-cutting decision needs an
[architecture decision record](../adr/README.md) (ADR), even when it affects only
one part of the system. ADRs constrain future work. The log holds the smaller,
local choices that do not need an ADR.

A log entry never changes or overrides an ADR. If you are not sure which one
applies, ask in the issue or pull request before you write either.

## When to add an entry

Add an entry only when all three conditions are true:

1. The issue, the requirements, the ADRs and earlier entries do not answer the
   question.
2. At least two options would really work.
3. Another choice would change behavior, an interface, safety, cost or later work.

Do not log names, layout or formatting. Do not add entries for past decisions
whose reason you would have to guess.

## How to add an entry

The author who settles the question adds the entry in the same pull request.

1. Choose the file for the affected part of the system, such as `profiles.md`, or
   `general.md` when no part fits. The files are in this directory. If the file
   does not exist, create it with a top-level heading that names the part. Never
   create a file without an entry.
2. Copy the [template](#template) to the end of the file.
3. Set the ID to `<issue>-<counter>`. The counter starts at 1 for each issue and
   continues across all files in this directory. If `42-1` is in `profiles.md`,
   the next entry for issue 42 is `42-2`, even in `general.md`.
4. Set the date of the decision as `YYYY-MM-DD` and write a short title.
5. Fill in every field:
   - **Gap:** the question, and what did not answer it.
   - **Options:** the arguments for and against each option. Mark the chosen one
     with **(chosen)**.
   - **Why:** the reason that settled it, and what would change the decision.
   - **Decided by:** `contributor` or `maintainer`, without a personal name.
   - **Requirement:** the document, test or code where the gap is now closed.
   - **Status:** `accepted`, or `superseded by <ID>`.
6. Use public facts only. Leave out private paths, hostnames and machine details.

To replace a decision, add a new entry and set the status of the old one to
`superseded by <ID>`, with the ID of the new entry. Keep the rest of the old entry
as it is.

## How to review an entry

The reviewer checks that:

- the question was really open;
- the options are genuine;
- the reason holds.

## Template

~~~markdown
## <issue>-<counter> (YYYY-MM-DD): <short title>

**Gap:** <The question, and what did not answer it.>

**Options:**

| Option | For | Against |
| --- | --- | --- |
| <Option A> **(chosen)** | <Arguments for> | <Arguments against> |
| <Option B> | <Arguments for> | <Arguments against> |

**Why:** <The reason that settled it, and what would change the decision.>

**Decided by:** <contributor or maintainer>

**Requirement:** <Where the gap is now closed.>

**Status:** <accepted, or superseded by another entry's ID>
~~~

## Example

This example is fictional. Issue 0, the `notes export` command and its document do
not exist, and the entry records no decision about this repository.

~~~markdown
## 0-1 (2000-01-01): Refuse to export over an existing file

**Gap:** What should `notes export` do when the target file already exists? The
issue asked only for an export to a new file. No ADR or earlier entry covers it.

**Options:**

| Option | For | Against |
| --- | --- | --- |
| Stop with an error **(chosen)** | Never destroys data | The user must remove the old file first |
| Replace the file | Repeated exports need no extra step | A mistyped path destroys a file |

**Why:** A lost file cannot be recovered, while an extra step costs little. A
request for scheduled exports would change the decision.

**Decided by:** contributor

**Requirement:** "Existing files" in the `notes export` command reference.

**Status:** accepted
~~~
