# Send a patch

You can send a commit to a forum by email, with no browser. This page is for anyone who has a commit to send and the address of the forum's category for patches. Its examples use `patches@forum.example.com`.

## Set up git send-email

Skip this if you have sent a patch with [`git send-email`](https://git-scm.com/docs/git-send-email) before. Otherwise, follow [git-send-email.io](https://git-send-email.io), which takes you through installing it and connecting it to your email provider.

Then, in your clone of the project, save the forum's address:

```sh
git config sendemail.to patches@forum.example.com
```

## Send your latest commit

1. Read what you are about to send:

   ```sh
   git show
   ```

   The forum publishes your name, the commit message with every address in it, and the diff. If the forum serves patch files, it publishes your email address in them.

2. Check the email without sending it. Look at who it goes to, because Git adds people from the commit as copied recipients. By default, a forum takes an email that goes to at most 10 people, itself among them.

   ```sh
   git send-email --dry-run -1
   ```

3. Send it:

   ```sh
   git send-email -1
   ```

   Where Git added recipients, it asks before it sends. If it asks which 8-bit encoding to declare, press Enter, whatever encoding your files are in. `git send-email --8bit-encoding=<encoding>` answers that question beforehand and labels the email, and changes none of the bytes of the diff.

The subject of the email is the title of the topic, and the commit message is the text of its post. [What a patch's post shows](patch-posts.md) describes the rest. If the forum refuses your email, it usually emails you the reason. If the post has no diff, see [When a patch isn't offered](patches-not-offered.md).

## Send a new version

Amend the commit, and send it with its version number:

```sh
git send-email -v2 -1
```

The subject then starts with `[PATCH v2]`. Raise the number each time, because by default Discourse refuses a topic from a member when it has the same title as another.

To say what changed since the version before, add `--annotate`, and write it below the `---` line in your editor. The forum shows what is there above the diff, and `git am` leaves it out of the commit.

## Send a series

Send all the commits that your branch has and `origin/main` doesn't:

```sh
git send-email --cover-letter --annotate origin/main
```

Git opens an editor for the cover letter and each patch. Write the series' title and purpose in the cover letter, which the forum posts like any other email. Each patch has a post, with its diff and patch file. The forum's admins choose whether the patches are in one topic or in several.

## Send someone else's commit

Send it as you would yours. Git puts the author's `From:` line in the body of the email, so the forum and `git am` credit the author, while the post is yours.

If someone emailed you the patch, don't forward their email, because the plugin leaves forwarded email to Discourse. Apply the patch in your clone with `git am`, and send the commit.

## Keep the patch as Git writes it

The plugin finds a patch in the plain text that `git send-email` sends by default, in [the form that `git format-patch` writes](patch-posts.md#which-emails-become-patches). In each of these it finds none, and Discourse trims the email like any other:

| Wrong | Why |
| - | - |
| `git send-email --attach` or `--inline`, or a patch file attached to an email | The diff is in an attachment. |
| `git send-email -p` or `--no-stat` | It leaves out the diffstat. |
| A diff pasted into an email | It has no `---` line or diffstat. |
| A patch with a quoted email from the forum above or under it | Those emails have secret keys, which anyone could use once they were published. |

Attach nothing else. Git reads every part of an email as part of the patch, so what is attached before the text ends up in the commit message.

A patch copied into webmail can be found and still not apply, because webmail programs wrap long lines and change spaces.
