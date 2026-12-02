# Check who sends your forum's email

Anyone can write any address in the From line of an email. Discourse posts an email as the member whose address is there, so a forum that checks nothing can be made to post as one of its members, its admins included.

This page is for the forum's admins. If a warning on your dashboard brought you here, start with the section on it:

- [Discourse isn't checking who sends email](#discourse-isnt-checking-who-sends-email)
- [A category that mirrors a mailing list skips the check](#a-category-that-mirrors-a-mailing-list-skips-the-check)

## How senders are checked

A mail server checks the sender of an email with DMARC, a standard that uses records which the owner of the sender's domain publishes. The result is pass, fail, or neither: neither is what an email has when its domain publishes no DMARC record. DMARC is about the domain. It can tell you that an email came from `example.com`, and it leaves the part before the @ to whoever runs that domain's email.

Discourse does no such check itself. Two things can act on one:

- **A mail server in front of Discourse** can refuse a forged email, so that Discourse never gets it.
- **Discourse** can read the result that a mail server wrote in the email, in a header called `Authentication-Results`, and hold the email for review when the result is fail. It does that only when the site setting `email in authserv id` has that server's name.

## Discourse isn't checking who sends email

You see this warning while `email in` is on, a category has an incoming address, and `email in authserv id` is empty. What to do depends on how email reaches your forum.

### With direct delivery

With direct delivery, the mail receiver that you run is the server to refuse forged email, before Discourse gets it. Discourse can't tell whether it does, so you see the warning either way.

1. Make sure that your mail receiver refuses email that fails DMARC. Discourse's guide to [direct delivery](https://meta.discourse.org/t/configure-direct-delivery-incoming-email-for-self-hosted-sites/49487) is the place to look for how.
2. Find the check named `git_patches_unchecked_senders` on the "Problem checks" page of the admin site, and ignore it there.

### With POP3 polling, or another mail server

Give Discourse the name of the server that checks your email.

1. Find the name. Look for your provider in Discourse's [guide to the setting](https://meta.discourse.org/t/134358). If it isn't there, look in an email that reached your forum:

   1. Send an email to your category's address from an account with a large email provider.
   2. Open the post it made, and choose the envelope icon beside the date.
   3. In the raw email, find the `Authentication-Results` header that has `dmarc=` in it. The name is the text before the first semicolon, which is `mx.mail.example` in this one:

      ```text
      Authentication-Results: mx.mail.example; dkim=pass header.d=example.com;
       spf=pass smtp.mailfrom=ada@example.com; dmarc=pass header.from=example.com
      ```

2. Put that name in the site setting `email in authserv id`, exactly as it is in the header, with the same capital letters.
3. Send another email, and check that its header has the name you put in the setting.

> [!WARNING]
> A wrong name fails silently. Discourse ignores results under any other name, so it holds nothing for review, and the warning on your dashboard goes away as it does with the right one.

If no email that reaches your forum has an `Authentication-Results` header with `dmarc=` in it, then your mail server checks nothing that Discourse can read. Ask your provider to check DMARC, or have your email go through one that does. Until then, you can [have staff approve patches](set-up-category.md#review-before-posting), which holds no email in the name of an admin or a moderator.

## A category that mirrors a mailing list skips the check

You see this warning when `email in authserv id` has a name, and a category with an incoming address has "Category mirrors a mailing list" turned on. Discourse skips the check for email sent to such a category. It skips other checks there too, such as whether the sender may post in the category, and whether the email is marked as spam.

Choose one:

- **Turn off "Category mirrors a mailing list"** for the category, if it isn't the copy of a mailing list. [Set up a category for patches](set-up-category.md#series-of-patches) explains what that changes for a series of patches.
- **Have the mailing list's server, or yours, refuse forged email** before it reaches Discourse. Then ignore the check named `git_patches_mirror_skips_sender_check` on the "Problem checks" page of the admin site.
- **[Have staff approve topics and replies](set-up-category.md#review-before-posting)**, and ignore the check. That holds no email in the name of an admin or a moderator.
- **Accept that someone could post as a member there**, and ignore the check.

## What happens to email that fails

| Email | What Discourse does with a result of fail |
| - | - |
| To a category, or a reply in one | Holds it for review, with the reason that it failed a DMARC check |
| To a group's inbox, or any private message | Refuses it, and tells the sender nothing |
| To a category that mirrors a mailing list | Posts it |

With a name in the setting, Discourse also holds an email for review when it would post in the name of someone other than the From line has. It does so for some email that comes by way of a mailing list, where the From line has the list's address and another header has the sender's.

[Set up a category for patches](set-up-category.md#review-before-posting) says what the review queue shows of a patch.

## What the check doesn't stop

With the right name in `email in authserv id`, Discourse still posts email to a category that mirrors a mailing list, and these:

- **Email with no result of fail.** Discourse accepts an email with a result other than fail, such as none or a temporary error, or with no result at all. So anyone can forge an address at a domain that publishes no DMARC record.
- **Email from someone else at the same domain**, when that domain's servers let one person send as another.
- **A patch that credits someone else.** A patch can have an author other than its sender, and nobody checks the author. The author line under a post has the name in the patch. [Apply a patch](apply-patches.md#read-the-commit) says what to rely on instead.
