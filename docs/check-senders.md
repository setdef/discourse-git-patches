# How to check who sends your forum's email

This guide is for an admin whose dashboard says one of these:

- Discourse isn't checking who sends email to the forum. [Have Discourse go by your mail server's check](#have-discourse-go-by-your-mail-servers-check), or [ignore the warning](#if-something-else-refuses-forged-email) if something else refuses forged email.
- Discourse skips the check for a category. Go to [If a category mirrors a mailing list](#if-a-category-mirrors-a-mailing-list).

Anyone can write any address in the `From:` line of an email. Until Discourse checks, it posts such an email as the member whose address it is, even an admin's. Mail servers can tell most forged addresses with a check called DMARC, and Discourse can go by what your mail server found.

## Have Discourse go by your mail server's check

1. Find out what your mail server calls itself. [Discourse's guide](https://meta.discourse.org/t/134358) has the names that some mail services use. For another server, look in an email:

   1. From an outside address at a large mail provider, send an email to a category of your forum.
   2. Open the post that it made, select the envelope beside the date, and choose **Raw**.
   3. Find the line that starts with `Authentication-Results:` and has `dmarc=` in it or in the lines after it. The name is the text up to the first semicolon, which is `mx.mail.example` here:

      ```text
      Authentication-Results: mx.mail.example; dkim=pass header.d=example.com;
       spf=pass smtp.mailfrom=ada@example.com; dmarc=pass header.from=example.com
      ```

   If there is no such line, your mail server doesn't check. Discourse's [mail receiver](https://github.com/discourse/mail-receiver) does by default, so rebuild one that is old. For another server, turn on its DMARC check, or ask your provider to. Then start again. Until then, you can [have staff approve patches](how-to/accept-patches.md#have-staff-approve-patches).

2. In the site settings, enter the name in `email_in_authserv_id`, exactly as the line has it, with the same capital letters.

3. Send another email, and check that its `Authentication-Results:` line has the name that you entered.

> [!WARNING]
> A wrong name fails silently. Discourse ignores results under any other name, because a sender can write such a line too. It then never holds an email for review, and the warning goes from your dashboard as it does with the right name.

From now on, an email that fails the check waits in the review queue, with the reason that it failed a DMARC check. An email that passes is posted as before, and so is one whose domain publishes nothing to check against. [About who a patch is from](explanation/senders.md#what-the-check-stops-and-what-it-doesnt) says what else the check doesn't stop.

## If something else refuses forged email

Your mail server may refuse email that fails DMARC before Discourse gets it. Discourse can't see that, so it warns you either way. Open **Admin > Problem checks**, find `git_patches_unchecked_senders`, and ignore it.

## If a category mirrors a mailing list

Discourse never checks the senders of email to a category that has **Category mirrors a mailing list** turned on, whatever `email_in_authserv_id` has. It skips other checks there too, such as whether the sender may post, and whether the email is spam. Choose one:

- **Turn off the mirror,** on the **Settings** tab of the category, if the category isn't the copy of a mailing list. If you turned it on so that the patches of a series arrive, [there is another way](how-to/accept-patches.md#let-a-series-arrive-whole).
- **Have your mail server, or the mailing list's, refuse forged email** before it gets to Discourse.
- **[Have staff approve patches](how-to/accept-patches.md#have-staff-approve-patches).** That doesn't hold an email in the name of an admin or a moderator.
- **Accept that someone could post as a member there.**

After any but the first, find `git_patches_mirror_skips_sender_check` in **Admin > Problem checks**, and ignore it.
