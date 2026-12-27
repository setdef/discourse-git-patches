# How to find out what became of a patch you sent

This guide helps you when a patch that you sent has no topic, or has a topic with no diff. Start from what you see.

## You got an email that says "Email issue"

The forum refused your patch. Discourse answers only the first email that it refuses for a reason in a day, so if you sent others, such as the rest of a series, look for each of them on the forum too. The subject has the reason:

| The subject has | What to do |
| - | - |
| Reply Not Allowed | Git sent the patch as an answer to another. [Send it again](send-another-version.md#send-the-same-version-again) with `--no-thread`. |
| Posting error | The email says what is wrong. Most often, another topic has the title, or the title has fewer than 15 characters. Send the patch with `-v2`, or give the commit a longer summary. |
| Posting error, and the email says "too similar to what you recently posted" | The forum posted another patch of yours with the same message minutes before. [See what to do about it](#the-email-says-that-your-patch-is-too-similar). |
| Too Many Topics | You've started as many topics as the forum takes from a member. Wait as long as the email says, and send again the patches that aren't on the forum. |
| Insufficient Trust Level | Your account may not start topics by email yet. Ask the forum's staff. |
| Invalid Access | The category doesn't take email from people with no account. Sign up with the address that you send from, and send the patch again. If you have an account, send from its address, or ask the staff whether you may post in the category. |
| Unknown To: Address | The address isn't one that the forum takes email at. Check `git config sendemail.to`. |
| Auto Generated Reply | The email came through a mailing list, or from an address such as `noreply@`. Send it from your address, straight to the forum. |
| Too Many Recipients | The email is to more people than the forum allows, which is 10 by default. Git may have added some from the commit. Send it with `--suppress-cc=all`. |

[What Discourse does with email](../reference/discourse-and-email.md#emails-that-discourse-refuses) has the other reasons.

## The email says that your patch is too similar

Less than five minutes before, the forum posted another patch of yours with the same message. Look for its topic:

- **If the topic shows the patch,** the one that was refused has the same changes. When those are the changes that you meant to send, you don't have to do anything. When you meant to send another version, your change wasn't in the email. `git show` shows what is in the commit. Add the change with `git commit --amend`, and [send the new version](send-another-version.md).
- **If the topic says that the patch can't be offered,** the one that was refused can't be either, for the same reason, and its changes may differ. [Deal with the reason](#the-topic-says-that-the-patch-cant-be-offered) in both, and send them again.

To post the same changes once more, such as with another author, wait five minutes, and send them with `-v2`.

## There is no topic, and no answer

1. Look in your spam folder for an answer from the forum, and look at the answers that you had today. Discourse answers only the first email that it refuses for a reason in a day. That one can be about another of your emails, such as a cover letter, and the reason holds for your patch as well.
2. Wait ten minutes. Some forums fetch their email every few minutes.
3. If you sent a series and have an account, see whether topics are still being added. The forum posts a member's patches [one after another](send-a-patch.md#send-a-series), and the last of them can take most of an hour on a forum with strict limits.
4. Ask the forum's staff. They can see whether the patch waits for a moderator, and they have [a guide for this](help-a-sender.md).

## The topic says that the patch can't be offered

The line under your message starts with "This email has a patch that can't be offered here", and goes on with the reason. Find the reason in [Messages](../reference/messages.md#reasons-that-a-patch-isnt-offered), which says what to do about each. The most common one is about characters that Discourse may have changed. Send the patch again without them:

```sh
git send-email --transfer-encoding=quoted-printable --subject-prefix="PATCH RESEND" -1
```

## The topic has a diff, and no command under it

Nothing is wrong. That forum shows diffs, and doesn't serve patch files.

## The topic has your message, and nothing under it

The forum took your email for an ordinary one. Check it against [what a forum doesn't take for a patch](send-a-patch.md#what-a-forum-doesnt-take-for-a-patch), and send the commit with `git send-email`.

If the email was in order, the forum may have the plugin turned off. Ask its staff.
