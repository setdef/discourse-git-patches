# Apply a patch

Under each patch's diff is a link to its patch file, and a command that gets the file and gives it to [`git am`](https://git-scm.com/docs/git-am), which makes a commit of it. This page is for anyone with a clone of the project the patch is for, and Git 2.39.2 or later. Those versions refuse patches that write in `.git` or beyond a symbolic link.

## Run the command

In your clone, on the branch where you want the commit, run the command from the post:

```console
$ curl -fsSL https://forum.example.com/git-patches/42.patch | git am
Applying: Greet by name
```

Git has made a commit in your clone, and run nothing from the patch. The commit has the author from the patch, and you as its committer. Its date is the one in the patch: `git send-email` sets that to the time of sending.

For a series, run the command of each patch, in the order of the numbers in their titles. The plugin makes no file of a whole series.

## Read the commit

Look at what you have before you build it, run it, or push it. Use the Git viewer you like, or:

```sh
git show
```

The commit is what counts. The post is a place to talk about it: people can edit its text, and the page leaves out a diff that is too long. Don't rely on the author, either. Anyone can send a patch with any name on it, and the post's account is the sender's only as far as the forum [checks its senders](check-senders.md).

To drop the commit, when it is your latest and you have nothing uncommitted to keep, run `git reset --hard HEAD~1`.

## If it doesn't apply

When the patch doesn't fit your branch, Git prints these lines, with hints, and waits:

```text
error: patch failed: greeting.rb:1
error: greeting.rb: patch does not apply
Applying: Greet by name
Patch failed at 0001 Greet by name
```

To go back to where you were:

```sh
git am --abort
```

Then try one of these:

- Check out the commit that the author started from, if the post says which, and run the command again.
- Add `-3` to the end of the command. Git then merges the patch, if your clone has the versions of the files that it was made from. Where it leaves conflicts, resolve them, `git add` the files, and run `git am --continue`.
- Ask the sender for a new version. Some mail programs damage the spaces and long lines of a patch, and the plugin doesn't check that a patch applies to anything.

## If nothing happens

If `curl` reports error 404, there is no file for you at that address. `git am` then gets nothing, makes no commit, and prints nothing. The reason is one of these:

- You can't see the post without logging in. [Save the file in your browser](#on-a-forum-where-you-have-to-log-in).
- The post is deleted or hidden.
- The forum serves no patch files, or the plugin is off there.

### On a forum where you have to log in

The command isn't logged in, so on such a forum, or in a private category, it gets nothing. Log in with your browser, choose "Patch file", and save the page as a text file. Then, in your clone:

```sh
git am ~/Downloads/42.patch
```
