# How to help someone whose patch didn't arrive

This guide shows a forum's staff how to find out what became of a patch email, and what to tell its sender. Ask the sender for the subject of the email, the address it came from, and the time.

## Look in the review queue

Open **Review**. A patch that waits there was held by Discourse, and has the reason with it, such as that the email failed a DMARC check, or that the category's topics need approval. Approve it, and the post has its diff and its patch file as any other does.

## Look in the email logs

You have to be an admin for this. Open **Admin > Email logs**.

1. On the **Rejected** tab, look for the sender's address. Select the error to see the email, and the answer that Discourse sent. [What Discourse does with email](../reference/discourse-and-email.md#emails-that-discourse-refuses) has each error and what to do about it. The common ones for patches are:

   - `Email::Receiver::ReplyNotAllowedError`: a patch of a series, after the first. [Let a series arrive whole](accept-patches.md#let-a-series-arrive-whole), or ask the sender to use `--no-thread`.
   - `RateLimiter::LimitExceeded`: the member has started as many topics as Discourse allows. For a patch, the forum sent them an email about it, or about another patch that day. Ask them to send it again when the limit is over, or raise [`max_topics_per_day`](../reference/settings.md#settings-of-discourse-that-matter-to-patches). For any other email, such as a cover letter, nobody was told.
   - `Email::Receiver::InvalidPost`: the answer says which rule the email breaks. If it says "too similar to what you recently posted", the member sent [the same patch](../reference/patch-emails.md#patches-with-the-same-message) twice within minutes, or two with one message that can't be offered for the same reason. The first one is on the forum.
   - `Email::Receiver::InsufficientTrustLevelError`: the member isn't in a group of `email_in_allowed_groups`.
   - `Email::Receiver::StrangersNotAllowedError`: the sender has no account, and the category doesn't take email from such people.

2. On the **Received** tab, look for the subject. If it's a link, it leads to the post. If it isn't, and the email isn't on the **Rejected** tab, the email is still waiting: in the review queue, or, for a member's patch, [for one of Discourse's limits to be over](../reference/patch-emails.md#patches-that-wait). A patch waits for a limit for less than an hour. Then it's a post, or on the **Rejected** tab.

3. If the email is on neither tab, Discourse never had it, or it was one that Discourse ignores: a second one with the same `Message-ID`, or one with a subject that your settings say to ignore. Look at the logs of your mail server. With POP3 polling, Discourse also passes over an email whose date is more than a week ago.

## The post says that the patch can't be offered

Find the reason in [Messages](../reference/messages.md#reasons-that-a-patch-isnt-offered). For most, the sender has to send the patch again, and the reason says how. Don't apply the patch from the raw email in the meantime. What kept it from being offered can make `git am` misread it too.

"Git isn't working on the forum's server" is yours to put right, and the sender doesn't have to do anything:

1. On the server, see whether the container has Git:

   ```sh
   cd /var/discourse
   ./launcher enter app
   git --version
   ```

   It has to be 2.47 or later. Discourse's Docker image has it, so a rebuild of the forum puts it back.

2. If Git is there, open `/logs` on the forum, and look for "Failed to read an email as a patch". The entry has what went wrong, such as that Git took too long, or that the disk is full. If one email has this reason and others don't, Git most likely took too long to read that one.

3. When Git works again, [save the patches](save-earlier-patches.md) of the emails that came in the meantime.

## The post has no diff, and doesn't say why

Select the envelope at the top of the post to read the email as it arrived.

- **If it has a diff in the form that Git writes,** the plugin was off when it came, or had an error, which is in `/logs`. [Save the patch](save-earlier-patches.md).
- **If the diff is attached or pasted, or the email was forwarded,** ask the sender to use `git send-email`. [Patch emails](../reference/patch-emails.md) has the rules.
- **If the email quotes one from the forum,** ask for the patch in an email of its own.
