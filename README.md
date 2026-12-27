# discourse-git-patches

A [Discourse](https://www.discourse.org) plugin for projects that take patches by email. A contributor runs `git send-email`, your forum posts the patch with its whole diff, and a maintainer makes the commit with one command.

[![Newest release](https://img.shields.io/github/v/release/setdef/discourse-git-patches)](https://github.com/setdef/discourse-git-patches/releases/latest)
[![CI](https://github.com/setdef/discourse-git-patches/actions/workflows/ci.yml/badge.svg?branch=trunk)](https://github.com/setdef/discourse-git-patches/actions/workflows/ci.yml)
[![MIT license](https://img.shields.io/github/license/setdef/discourse-git-patches)](LICENSE)

Discourse can already make a topic of an email. When the email is a patch, though, Discourse cuts it off at the line `---`, and the diff comes after that line. With this plugin, the forum has the whole patch, and people can review it, discuss it, and apply it there. A contributor needs an email address, and doesn't need an account unless you ask for one.

## From an email to a commit

1. Ada has a commit for your project. She sends it to your forum's address for patches:

   ```sh
   git send-email --to=patches@forum.example.com -1
   ```

2. The forum makes a topic of it, titled "[PATCH] Greet everyone". The post has Ada's message, her name, the diff, and a command:

   ```text
   Greet everyone

   A greeting is for each person in the room.

   Author: Ada Example

    greeting.txt | 2 +-
    1 file changed, 1 insertion(+), 1 deletion(-)

   diff --git a/greeting.txt b/greeting.txt
   index e965047..991915b 100644
   --- a/greeting.txt
   +++ b/greeting.txt
   @@ -1 +1 @@
   -Hello
   +Hello, everyone

   Patch file: curl -fsSL https://forum.example.com/git-patches/42.patch | git am
   ```

3. Cy, a maintainer, runs that command in a clone of the project. Git makes Ada's commit there, with her name, her date, and her message:

   ```text
   Applying: Greet everyone
   ```

   Cy reviews the commit with `git show`, and then pushes it or drops it.

## What it adds to Discourse

| | Discourse alone | With this plugin |
| - | - | - |
| The diff | Discourse cuts it off. | It's under the message, in a code block. |
| A commit with a summary and no other message | Discourse refuses the email, because nothing is left of it. | It's posted like any other patch. |
| The commit message | Discourse formats it as Markdown. | It's as the author typed it. |
| A series that a member sends all at once | Discourse posts the first patch, drops each that comes within 15 seconds of it, and tells nobody. | Every patch is posted, one after another. |
| Applying the patch | Someone on the staff opens the raw email and saves it to a file. | One command does it, for anyone who can see the post without logging in. Others download the patch file. |

You could turn off Discourse's setting `trim_incoming_emails` instead. Discourse would then keep the diff and format it as Markdown, and it would leave the signatures and quotations in every other email to your forum.

You can rely on the command. `git am` makes the same commit of the patch file as it makes of the email. The plugin has Git read both, and when Git reads something different in them, the post gives the reason in place of the command. The patch is saved apart from the post, so editing the post doesn't change it.

Discourse treats all other email as it did before, answers to patches included.

## Requirements

| For | You need |
| - | - |
| The forum | Discourse 2027.1.0-latest or later, on a server where you can edit `app.yml` and rebuild. **Admin > Dashboard** shows your version. If a company hosts your forum, the company chooses its plugins. |
| Taking patches | Email that reaches the forum, by [direct delivery](https://meta.discourse.org/t/49487) or [POP3 polling](https://meta.discourse.org/t/14003). Discourse's guides set up either one. |
| Applying a patch | `curl`, and Git 2.39.2 or later. When an older Git applies a patch made to do harm, the patch can write files outside the clone. |

For an older Discourse, [Requirements](docs/reference/requirements.md) lists the version of the plugin to install.

## Installation

1. In **Admin > Backups**, back up the forum, and download the backup.

2. On the server, open `/var/discourse/containers/app.yml`, the file that Discourse is built from. Add the last line of this example below the line for `docker_manager`, with the same indentation:

   ```yaml
   hooks:
     after_code:
       - exec:
           cd: $home/plugins
           cmd:
             - git clone https://github.com/discourse/docker_manager.git
             - git clone --branch v1.0.0 https://github.com/setdef/discourse-git-patches.git
   ```

   If the line for `docker_manager` has `sudo -E -u discourse` before `git`, put that in your line too.

3. Rebuild the forum. It's offline until the rebuild ends.

   ```sh
   cd /var/discourse
   ./launcher rebuild app
   ```

4. Open **Admin > Plugins**. The plugin is in the list, and it's on.

[Discourse's guide to installing plugins](https://meta.discourse.org/t/19157) has more about `app.yml`.

## Opening a category to patches

1. If email doesn't reach your forum yet, follow Discourse's guide to [direct delivery](https://meta.discourse.org/t/49487) or [POP3 polling](https://meta.discourse.org/t/14003). With POP3 polling, also have your mail provider forward the address in step 3 to the mailbox that Discourse reads.

2. In the site settings, turn on `email_in`.

3. Make a category for patches, or edit one. On its **Settings** tab, under **Email**, enter an address such as `patches@forum.example.com` in **Custom incoming email address**.

4. Decide who can send patches. At first, only staff and members at trust level 2 or higher can.

   - For people with no account, turn on **Accept emails from anonymous users with no accounts**, below the address.
   - For every member, add the group `trust_level_0` to the site setting `email_in_allowed_groups`.

> [!WARNING]
> By default, Discourse believes the `From:` address of an email, so anyone can post as one of your members, or as you. Before you publish the address, follow [How to check who sends your forum's email](docs/check-senders.md). It has the steps for having Discourse hold forged email for review, and for a mail server that doesn't check senders yet.

## Sending the first patch

Try it yourself, with a commit of yours in a clone of any project.

1. Tell Git which mail server sends your email. You do this once on each computer. Your email provider's help pages have the values:

   ```sh
   git config --global sendemail.smtpServer smtp.example.com
   git config --global sendemail.smtpServerPort 587
   git config --global sendemail.smtpEncryption tls
   git config --global sendemail.smtpUser ada@example.com
   ```

   For port 465, use `ssl` in place of `tls`. If Git says that `send-email` isn't a Git command, install your system's package `git-email`.

2. Git sends from the address in `user.email`. Check that it's the address of your account on the forum:

   ```sh
   git config user.email
   ```

3. In the clone, save the address of the category. The second setting has Git write letters such as "ë" in plain ASCII, so that they reach the forum unchanged:

   ```sh
   git config sendemail.to patches@forum.example.com
   git config sendemail.transferEncoding quoted-printable
   ```

4. Send your newest commit. Git shows you the start of the email, and sends it when you answer `y`. If Git asks for a password, it's the one for your email. Some providers, such as Gmail, have you make an app password for this.

   ```sh
   git send-email -1
   ```

5. Open the category. Your patch is a topic there, with its diff.

6. Apply it as a maintainer would. Make a branch from the commit before yours:

   ```sh
   git switch -c try-patch HEAD~1
   ```

   Then copy the command under the diff, and run it on that branch. `git show` has your commit again, made from the email.

If no topic comes, open **Admin > Email logs**. The **Rejected** tab has the emails that Discourse refused, with the reason for each.

## Settings

The plugin has two site settings. Both are on by default.

| Setting | While it's off |
| - | - |
| `git_patches_enabled` | The plugin does nothing, except that patches which were waiting for one of Discourse's limits still get their turn, as ordinary email. Diffs and patch files are gone from the forum, and come back when you turn it on. |
| `git_patches_serve_files` | Posts have the diff, and don't have the patch file or the command. |

A patch file has the author's email address in it, because the commit needs one, and anyone who can see the post can open the file. If your forum can't publish addresses, turn off `git_patches_serve_files`.

## Limitations

- **Series.** Each patch of a series becomes a separate post with a separate command, and there is no command for the whole series. Git sends the second and later patches as answers to the first, and Discourse refuses those while `reply_by_email_enabled` is off. Turn that on, or have people send a series with `git send-email --no-thread`.
- **Long series.** Discourse lets a member who isn't on the staff start a topic every 15 seconds, and 20 in a day. The forum posts the patches of a series at that pace. It refuses those over the day's limit, and sends the member an email that says so.
- **Private categories.** The command works for posts that anyone can see. For others, open **Patch file** in the browser where you're logged in, save it, and give the file to `git am`.
- **Patches in other forms.** The plugin finds patches in the text of an email, as `git send-email` writes them. Discourse treats an attached or forwarded patch as ordinary email.

## Documentation

The [documentation site](https://dgpatches.setdef.com/docs/) has these pages for each minor version from 1.0 on, as of its highest release. Choose the one marked **latest** for the newest release. The pages marked **trunk** can describe what no release has yet. For a release before 1.0.0, read the pages at its tag on GitHub.

The documentation has these parts:

- [Tutorials](docs/tutorials/README.md) teach you to send a patch and to apply one, in a practice project on your computer.
- [How-to guides](docs/how-to/README.md) have the steps of one task each, for people who send patches, people who apply them, and a forum's staff.
- [Reference](docs/reference/README.md) has every setting and message, which emails count as patches, and the public API: what stays the same until the next major version.
- [Explanation](docs/explanation/README.md) has the reasons: why people send patches by email, why some patches aren't offered, and what the plugin keeps about people.
- [Changelog](CHANGELOG.md) lists what changed in each version. Read it before you [upgrade](docs/how-to/upgrade.md).

## Questions and problems

Ask questions and report bugs in the [discourse-git-patches category](https://forum.setdef.com/c/discourse-git-patches) of the setdef forum. For a bug, give your versions of the plugin and of Discourse, and say what you did, what you expected, and what happened. Anyone can read the forum, so put invented names and addresses in any email that you show.

Report a vulnerability in private. The [security policy](SECURITY.md) has the form for it, and says what to write.

## Contributing

The project takes changes as patches by email, the way this plugin has a forum take them. Send your commit to the project's category on the setdef forum:

```sh
git send-email --to=replies+discourse-git-patches@forum.setdef.com -1
```

Take your patch, your name, and your email address to be public from then on. [How to send a patch to a forum](docs/how-to/send-a-patch.md) has the rest, such as how to send a series. The project doesn't take pull requests.

Before you start, read [CONTRIBUTING.md](CONTRIBUTING.md), which has the rules that every change follows. The [contributor documentation](docs/contributors/README.md) explains the choices in the code that look odd at first.

## License

discourse-git-patches is under the [MIT license](LICENSE).

## How this was made

I use three words for how code and prose comes to exist. Code or prose I wrote, I typed by hand, with nothing generated. Code or prose I wrought, an AI agent generated while I iterated with it, and I reviewed every change before committing it, so I take responsibility for every diff. Code or prose I requested, an agent built with little or no review from me, in the style of a "dark factory."

The code, tests, and documentation of discourse-git-patches, this README included, were requested. Agents built them from my goals and decisions, with little review of the diffs. In place of review, the project's rules require a test for every change in behavior that fails without the change, a miss rate of 0% in mutation testing (the tests catch every fault that a tool puts into the code on purpose), and RuboCop and Syntax Tree with no errors or warnings. Before each release, CI runs the tests inside Discourse and rehearses an upgrade from every earlier release. [declare-ai.org](https://declare-ai.org/1.0.0/total.html).
