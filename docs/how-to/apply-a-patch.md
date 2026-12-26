# How to apply a patch from a forum

This guide shows you how to turn a patch on a forum's page into a commit in your clone, look it over, and keep it or drop it. If `git am` is new to you, [practice first](../tutorials/apply-your-first-patch.md).

Use Git 2.39.2 or later. With an older one, a patch written to do harm can write files outside your clone.

## Try the patch on a branch

1. Read the message and the diff on the page, and decide whether the patch is worth trying. Nothing in it runs until you run it.

2. In your clone, commit or put away your changes, and make a branch where the patch should go:

   ```sh
   git switch main
   git switch -c try-patch
   ```

3. Copy the command under the diff, and run it there. For the post whose patch file is `42.patch`, it is:

   ```sh
   curl -fsSL https://forum.example.com/git-patches/42.patch | git am
   ```

   Git answers `Applying:` and the summary of the commit. If it says that the patch does not apply, see [How to apply a patch that doesn't fit your branch](resolve-a-conflict.md).

4. Review the commit, not the page. The page leaves out a diff that is very long, and swaps some characters for symbols. The commit has everything:

   ```sh
   git show
   ```

   Look at the author and at every file that changes before you run the project's code or its tests.

5. Keep the commit, or drop it with its branch. To keep it:

   ```sh
   git switch main
   git merge try-patch
   ```

   To drop it:

   ```sh
   git switch main
   git branch -D try-patch
   ```

The commit has the author that the patch gives, and that is whatever the sender wrote. If it matters to your project who wrote a change, read [About who a patch is from](../explanation/senders.md).

## Apply a series

Apply the patches of a series in the order of their numbers, `[PATCH 1/3]` first. Each has its command, and there is no file for the whole series. They're in topics of their own, or in one topic as answers to the first.

If the author sent the series again, use only the patches of the newest version, which have the same number after the `v`, as in `[PATCH v2 1/3]`.

## When you have to log in to see the patch

The command has no part of your login in it. For a post that only members can see, `curl` says that the address answered with error 404, and `git am` gets nothing.

Open **Patch file** on the page in the browser that you're logged in with, and save it. The browser calls it by its number, such as `42.patch`. Then give Git the file:

```sh
git am ~/Downloads/42.patch
```

A script can [send an API key](../reference/patch-files.md#who-can-open-a-patch-file) instead.

## When something goes wrong

| You see | What to do |
| - | - |
| `curl: (22) The requested URL returned error: 404`, or the same with another number | Nothing was applied. [Log in to download the patch](#when-you-have-to-log-in-to-see-the-patch). If you can't see the post either, it's gone. |
| `patch does not apply` | Follow [How to apply a patch that doesn't fit your branch](resolve-a-conflict.md). |
| `previous rebase directory .git/rebase-apply still exists` | An earlier `git am` is waiting for you. End it with `git am --abort`, and start again. |
| `Dirty index: cannot apply patches` | You have changes that you've staged and not committed. Commit them, or put them away with `git stash`. |
| `This email has a patch that can't be offered here` on the page | There is no file. Ask the sender to send it again, and point them to [the reason](../reference/messages.md#reasons-that-a-patch-isnt-offered). |
