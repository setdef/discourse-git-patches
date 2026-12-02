---
status: accepted
date: 2026-11-30
deciders: 'Not recorded. An AI agent wrote the commit that made the change, "feat: keep a patch apart from its post''s text, like an attachment".'
---

# A patch is kept apart from its post, in a custom field, and drawn under the post's cooked HTML

## Context and Problem Statement

Versions 0.1.0 and 0.1.1 put the diff of a patch in the post's Markdown, and made the patch file from the email that Discourse kept. A post's author, staff, and members at trust level 4 can change that Markdown in Discourse's edit box. Nobody can edit what a mailing list delivers, and the project's promise is that a patch reaches the maintainers as its author wrote it, ready for `git am`. Where does the plugin keep the patch that arrived with a post, so that the page and the file show what was sent?

## Decision Drivers

* Nobody changes what somebody else sent. A patch is a record of what arrived, and the post's text is what the edit box opens.
* The patch goes where the post goes, when a moderator moves the post or gives it to another account.
* The patch outlasts the email, which Discourse erases when an admin anonymizes an account.
* Only people who can see the post get the file.
* The sender of an email doesn't decide how much work each visit to the forum costs.

## Considered Options

1. A custom field of the post, drawn under the post's cooked HTML, with the file served at an address of the plugin's
2. The email that Discourse keeps, read again for each visit
3. An upload
4. The diff in the post's text, as in 0.1.x, with the file offered only while the text matches the email
5. The diff in a locked post
6. A table of the plugin's in the database

## Decision Outcome

Chosen: option 1, because it keeps the patch out of the edit box, moves it with the post, keeps it after Discourse erases the email, and lets the file go to the people who can see the post, with no migration. Discourse copies a post's custom fields when a moderator moves the first post of a topic, and a post that gets a new owner keeps them. The plugin draws the patch into the cooked HTML, not with a serializer and a component in the app, because Discourse makes notification emails, search, and the page for readers without JavaScript from the cooked HTML.

Option 2 lost because Discourse erases the email when an admin anonymizes an account, and because a reader that runs for every visit lets a stranger decide how much work each visit costs. Option 3 lost because the post's text has to link to an upload, so anyone who can edit the post can remove the link, and because by default Discourse serves an upload without asking who can see the post. Option 4 lost because, in the versions that had it, anyone who could edit the post could change what somebody else sent, Discourse changed some spaces in a post's text, so that a patch with a no-break space never matched its email, Discourse's limit on the length of a post was a limit on patches, and each new way to edit a post was a new way around the comparison. Option 5 lost because staff can still edit a locked post, and its author can no longer edit the text, which is theirs to edit. Option 6 lost because a custom field already follows a post when someone moves it, and needs no migration.

How it works is in [docs/contributors/README.md](../contributors/README.md#a-patch-stored-twice), under "A patch stored twice", "Changes kept in two forms", and "HTML from the server".

Confidence: the record states none. The specs under Confirmation show that a saved patch survives edits, moves, a new owner, review, and anonymization, and that the file goes only to people who can see the post. The options were compared in argument, never by measurement.

### Consequences

* Good, because the file is the patch that arrived, whatever the post's text and the email become, and search finds a post by its diff.
* Bad, because each patch is kept twice, since Discourse keeps the email as well, and a fault in the reader stays in the patches that it saved: a fixed reader doesn't correct them.
* Bad, because Discourse keeps a custom field as JSON, which has no bytes, so changes that aren't text need a second form, in Base64, and the largest field that Discourse keeps, 10,000,000 bytes, limits the size of a patch.
* Bad, for whoever runs the forum, because a diff is on a page only while the plugin is on. Turning the plugin off takes the diffs off the pages once Discourse cooks them again, and the saved patches stay in the database.
* Bad, for whoever maintains the plugin, because the plugin has to erase an anonymized author's address from what it saved, and posts made by 0.1.x needed a job and a task to get saved patches.

### Confirmation

`ruby bin/rspec-in-discourse` runs [spec/integration/saved_patch_spec.rb](../../spec/integration/saved_patch_spec.rb), which fails when an edit, a move, a new owner, review, or anonymization loses or changes a saved patch, or when a search doesn't find its diff. It also runs [spec/requests/patches_controller_spec.rb](../../spec/requests/patches_controller_spec.rb), which fails when the file goes to someone who can't see the post, or comes from the post's text or its email in place of the saved patch.

## More Information

How the plugin reads the patch that it saves is the decision in [ADR 0002](0002-git-reads-the-email-and-the-file.md).
