# How to send a patch to a forum

This guide shows you how to send one commit, or a series of them, to a forum that takes patches by email. It assumes that your commits are ready. If you've never sent a patch, [practice first](../tutorials/send-your-first-patch.md).

You need the address that the forum's category takes patches at. The project's page or a pinned topic in the category should have it. Here it's `patches@forum.example.com`.

> [!WARNING]
> Everyone who can read the category can read your patch: your name, the message, and every line of the diff. Unless the forum has turned that off, they can also open the patch as a file with your email address in it. The forum emails posts to members, and nobody can call those emails back.

## Set up Git once

1. Have Git send through your mail account, as [git-send-email.io](https://git-send-email.io/) shows for your system and provider.

2. Pick the address to send from. The forum knows you by it. If you have an account on the forum, send from the account's address. If you don't, find out whether the category takes email from people with no account.

3. In your clone of the project, save the forum's address, and have Git write every email in plain ASCII:

   ```sh
   git config sendemail.to patches@forum.example.com
   git config sendemail.transferEncoding quoted-printable
   ```

   Without the second setting, a letter such as "ë" in a name, a message, or a file [can keep your patch from being offered](../explanation/files-and-commits.md#letters-that-change-on-the-way).

## Send one commit

Send the newest commit of your branch:

```sh
git send-email -1
```

Git shows the start of the email. Check `Subject:` and who gets it: Git copies in people whom the commit credits, and by default a forum refuses an email to more than 10 people, itself included. Then answer `y`. To look without sending, add `--dry-run`.

If Git asks which 8-bit encoding to declare, press Enter.

To tell the maintainers something that shouldn't be in the commit, such as how you tested it, add `--annotate`. Git opens the email in your editor before it asks. Write below the line `---`, and above the list of files:

```sh
git send-email --annotate -1
```

Your note is on the forum's page with the diff, and it isn't in the commit.

## Send a series

Send every commit that your branch has and `origin/main` doesn't:

```sh
git send-email --no-thread origin/main
```

Each patch becomes a topic, whose title starts with `[PATCH 1/3]`, `[PATCH 2/3]`, and so on. To introduce the series, add `--cover-letter --annotate`. Git opens a letter for you to write, and the forum posts it like any other email.

`--no-thread` matters. Without it, Git sends each patch after the first as an answer to the first, and a forum that doesn't take answers by email refuses all of those. Leave it out only when the project says that its category mirrors a mailing list, or that its forum takes replies by email.

If you have an account on the forum and you aren't on its staff, your patches become topics one after another. Discourse takes a topic every 15 seconds from a member, and 20 in a day, unless its admins have changed that. The rest of a series waits on the forum, so send it all at once. Within an hour, each patch is a topic, or the forum has refused it and sent you an email that says why. It sends that email once a day, so when you get one, look for your other patches too.

> [!WARNING]
> A cover letter is ordinary email, which doesn't wait. Discourse drops one that comes less than 15 seconds after your last topic, and doesn't tell anybody. See that one series is on the forum before you send another with a letter.

## Send someone else's commit

Send it as you would yours. Git writes the author's name at the top of the text, so the commit stays theirs, and the post is yours.

If they emailed you the patch, don't forward the email. Apply it in your clone with `git am`, and send the commit.

## See that it arrived

Open the category. Your patch is a topic with your commit's summary for a title, and the diff is under its message. It takes from a few seconds to a few minutes, by how the forum gets its email. For a member, each further patch of a series takes 15 seconds or more.

Look for each patch that you sent. When Discourse refuses several of your emails for one reason, it answers only the first of them that day.

If the topic isn't there, or has no diff, [find out what became of it](solve-a-sending-problem.md).

## What a forum doesn't take for a patch

Send with `git send-email`. The forum treats these like any other email, without a diff or a file:

- a patch that is attached, whether by hand or with `--attach` or `--inline`
- a patch with no list of changed files, as `--no-stat` makes it
- a patch that you forward
- a patch with a quoted email from the forum above or under it, because those have secret keys in them

Don't copy a patch into a mail program either. The forum may take it, but many mail programs wrap long lines and change spaces, and then it doesn't apply. And don't attach anything to a patch. Git reads attachments as part of the email, and one that comes before the text ends up in the commit message.

[Patch emails](../reference/patch-emails.md) has the exact rules.
