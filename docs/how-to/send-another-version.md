# How to send another version of a patch

This guide shows you how to replace a patch that you sent, after a review or after you found a mistake in it.

1. Change the commit itself, so that the new version stands without the old one:

   ```sh
   git commit --amend
   ```

   For a commit further down in a series, use an interactive rebase.

2. Send it with the number of the version:

   ```sh
   git send-email --annotate -v2 -1
   ```

   Below the line `---`, write what you changed, and paste the address of the first version's topic. The forum doesn't connect the two topics, so this is how readers get from one to the other.

   For a series, send all of it again, changed or not: `git send-email --no-thread -v2 origin/main`.

3. Post the address of the new topic in the old one, or [take the old patch back](take-back-a-patch.md).

The subject starts with `[PATCH v2]`, and so does the title of the topic. If you have an account on the forum, the number does more than tell people what to read: Discourse refuses a member's topic whose title another topic has.

Send a patch as an answer to the first version, with `--in-reply-to`, only when the project says that its category mirrors a mailing list. Such a category keeps all the versions in one topic. Other forums can refuse the email.

## Send the same version again

If the forum lost or refused your patch, and you've dealt with the cause, send it with a subject that says so:

```sh
git send-email --subject-prefix="PATCH RESEND" -1
```

Don't have your mail program send the old email again. Discourse ignores an email with a `Message-ID` that it has had before.
