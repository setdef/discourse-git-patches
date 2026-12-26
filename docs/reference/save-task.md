# The task `git_patches:save`

This Rake task saves the patches of posts that were made from email and have no saved patch. It runs on the forum's server, in the container:

```sh
rake git_patches:save
rake git_patches:save SAVE=1
```

| Variable | Effect |
| - | - |
| None, or `SAVE` with any other value than `1` | The task lists the posts, and changes nothing. |
| `SAVE=1` | The task lists the same posts, and saves their patches. |

[How to show the patches of earlier emails](../how-to/save-earlier-patches.md) has the steps to use it safely.

## Which posts it takes

Posts that all of this is true of:

- Discourse made them from an email, and still has the email.
- They have no saved patch, and no reason saved for not offering one. A post whose reason is that Git wasn't working is taken again.
- They aren't deleted, and they're ordinary posts, not whispers. Hidden posts, and posts in private categories and private messages, are among them.
- Their email is a [patch email](patch-emails.md).

It passes over the posts of anonymized accounts, because Discourse has erased their emails. It also passes over emails that were forwarded, and emails that quote a key of the forum's.

Discourse keeps an email after it may have converted it. So a patch with letters such as "ë" in unencoded form is left, whatever way its email came.

## What it changes with `SAVE=1`

- It saves the patch with the post. The post then has the diff, and its patch file, if `git_patches_serve_files` is on.
- If the text of the post has the whole diff, as v0.1.0 and v0.1.1 posted it, the task takes the diff and the author line out. A diff that someone has changed stays in the text, and the one from the email is shown as well.
- If the text is the commit message as v0.1.0 posted it, the task puts the message in a code block.
- It doesn't record an edit, or move a topic up the list.

## What it prints

One line for each post, and then the totals:

```text
https://forum.example.com/t/patch-greet-everyone/17/1 Greet everyone
https://forum.example.com/t/patch-add-a-menu/18/1 is left as it is, because of its email: Discourse may have changed characters in it on arrival, which git send-email --transfer-encoding=quoted-printable prevents
Posts left as they are: 1
1 of the posts above would each show the diff of the email they were made from.
Anyone who can see a post could open its patch file, which has the author's
email address, while git_patches_serve_files is on.
To save them, back up the forum, and run this again with SAVE=1.
```

With `SAVE=1`, the last line is `Patches saved:` and their number, in place of the last four.

`rake -T` lists the task as "Save the patches of emails posted before the plugin saved them: lists them, and the posts that it leaves as they are, and saves the patches with SAVE=1".

The reasons are [those that a post has](messages.md#reasons-that-a-patch-isnt-offered).

While `git_patches_enabled` is off, the task prints "Turn on git_patches_enabled first, to show what this saves.", does nothing, and ends with status 1.
