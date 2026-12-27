# Evidence

Anyone can check what this project says of itself. [Checks to run](#checks-to-run) has the commands, and [Ways to be wrong](#ways-to-be-wrong) is for when one has passed.

## Checks to run

There are two commands, and each needs `BUNDLE_PATH`, as [CONTRIBUTING.md](../../CONTRIBUTING.md#committing-to-the-trunk) says:

- `bundle exec rake` runs the quality gates, which are `lint`, `format`, and `specs`. Run it before each push.
- `bundle exec rake everything` runs every check in this table, one after another, and takes hours.

Name checks to run only those, in quotes because some shells read square brackets themselves: `bundle exec rake "everything[commands,compare]"`. Each command runs every check it has, whichever fail, and then names those that failed. A quality gate also fails when it writes a warning on standard error. The times are for a computer that has run the check before.

| Question | Check | When | Minutes |
| - | - | - | - |
| Is the Ruby as RuboCop and Syntax Tree have it? | `lint`, `format` | Before a push, and in CI | 1 |
| Do the parts that need no Discourse do what they should, with every line and branch run? Does the Git here read a name to its end and no further? Do the links lead somewhere, is no file private, and can Cutter write the next version? | `specs` | Before a push, and in CI | 1 |
| Would the documentation site still build, with the pages of the docs and no others? | `site` | In CI | 1 |
| Do the Git commands in the pages run, and do the tutorials print what they show? | `commands` | By hand | 1 |
| Does `git am` make the same commit of a patch file as of the email, with the Git here? | `compare` | By hand | 2 |
| The same of what `git send-email` sends? | `compare-sent` | By hand | 4 |
| The same with the Git in Discourse's image? | `compare-in-discourse` | Each day | 6 |
| Does the plugin do what it should in Discourse, within its budgets of processor time? | `specs-in-discourse` | In CI | 8 |
| Does a post show what it should in a browser? `tmp/screenshots/index.html` has a picture of each state to look at. | `browser` | In CI | 3 |
| Do posts that each earlier version made survive an upgrade? | `upgrade` | In CI | 3 |
| Would a spec fail if the code were wrong? | `mutants` | Each day | 240 |

`lint`, `format`, and the specs that read the repository's files take the files that Git tracks, so `git add` a new file before you run them. `site` builds what you've committed.

`commands` and `compare-sent` need `git send-email`, which some systems have in another package than Git. `site` needs podman or docker, as [Look at the documentation site](#look-at-the-documentation-site) says. Every check that has `discourse` in its name, and `browser`, `upgrade`, and `mutants`, need one of them too, and fetch Discourse and its gems the first time, which takes ten minutes more. `upgrade` also needs the repository's tags. Only one of them runs at a time with one copy of Discourse: another waits, and says so.

Give `bin/compare-with-git-am` a number of emails and a seed to try others: `bundle exec ruby bin/compare-with-git-am 2000 50000`. With `--repository=PATH` it sends the commits of a repository that you have the right to copy, in a clone, and changes nothing there.

`mutants` runs [Poka-Yoke Mutation](https://github.com/setdef/PokaYokeMutation), whose command is `pym`. In its output, a mutant is a red rabbit, a spec is a poka-yoke, and a mutant that survived is `FalselyAccepted`, or `NoControls` when no spec ran its code.

To find out whether a spec catches one mutant, give `bin/pym-in-discourse` the file: `ruby bin/pym-in-discourse lib/git_patches/patch.rb`. A mutant can take a limit off a program that writes without end, so use it rather than `pym` alone, which lets such a program fill the disk.

### When each check runs

- **Before a push**, `bundle exec rake` runs the quality gates at once, and takes about a minute. `specs` runs the specs in as many processes as there are processors, in a random order, and leaves out the examples marked `after_push`. After a failure it prints, for each process that failed, the command that runs its specs in the same order again. CI runs those, and `bundle exec rspec spec/lib --tag after_push` runs them alone. Mark an example so only when it would slow the others, or hold more memory than a check before every push should. The one example marked so has the mail gem hold about a gigabyte, and each program that a spec starts after it then takes several times as long to start.
- **In CI**, GitHub runs [.github/workflows/ci.yml](../../.github/workflows/ci.yml) for pushes to trunk, one run at a time, each for the newest commit pushed. Cutter releases a commit only when every other job of its run passed. When the changelog lists something new, a passing run for trunk first writes the version into the files that [.config/cutter.yml](../../.config/cutter.yml) lists, and the run of that commit releases it. The `discourse` job calls Discourse's plugin workflow, whose jobs run RuboCop and Syntax Tree on the Ruby files, and every spec in Discourse, the browser specs and the `after_push` examples among them, with no measure of coverage. CI and `bin/in-discourse` test in the Discourse commit and the test image in [.config/discourse.yml](../../.config/discourse.yml). The `upgrade` job runs `bin/rehearse-upgrade`, as the check of that name does, and the `site` job runs `bin/build-site`, so a commit that would stop the documentation site from being built isn't released.
- **To publish the site**, GitHub runs [.github/workflows/docs.yml](../../.github/workflows/docs.yml) for each push to trunk, and after each release.
- **Each day**, [.github/workflows/daily.yml](../../.github/workflows/daily.yml) starts the four checks that follow on trunk, and files an issue when it can't. Its schedule asks GitHub for 48 runs a day, and [the first after midnight UTC starts the checks](README.md#48-runs-a-day-for-checks-that-run-once). To run all four at once, start **Daily checks** from the Actions tab. [.github/workflows/overdue.yml](../../.github/workflows/overdue.yml) files an issue when one of the four hasn't run for two days.
- **Mutation testing** is `mutants`, from [.github/workflows/mutation.yml](../../.github/workflows/mutation.yml). When it fails, a job files an issue, which stays open until a run passes.
- **The comparison with `git am`** is `compare-in-discourse`, from [.github/workflows/git-am.yml](../../.github/workflows/git-am.yml). When an offered patch differs from `git am`, a job files an issue with the emails' numbers and the command that compares one again. When the comparison can't finish, it files another, so that neither hides the other. Each stays open until a run passes, and lists only what the first failing run found.
- **The newest Discourse** is tested in [.github/workflows/newest-discourse.yml](../../.github/workflows/newest-discourse.yml). Its `discourse` and `upgrade` jobs test what CI's jobs of those names test, in the newest commit of Discourse's `latest` branch and the newest test image. When they pass, a job commits that Discourse to trunk, in [.config/discourse.yml](../../.config/discourse.yml), and starts CI. After you pull such a commit, the next check in Discourse fetches Discourse and its gems again. When they fail, the file stays as it is, and a job files an issue, which stays open until a run passes. To choose a Discourse yourself, run `ruby bin/pin-discourse COMMIT NAME@sha256:DIGEST`, and commit the file.
- **The newest RDoculous** builds the documentation site in [.github/workflows/newest-rdoculous.yml](../../.github/workflows/newest-rdoculous.yml), as the `site` job of CI does, when a release is newer than the one in [.config/rdoculous/Dockerfile](../../.config/rdoculous/Dockerfile). When the site is as it should be, a job commits that release to the file on trunk, and starts CI. When it isn't, the file stays as it is, and a job files an issue with the command that builds the site with the release. The issue stays open until a run passes.
- **By hand**: `commands`, `compare`, and `compare-sent` ask the Git on your computer, and two of them need `git send-email`, so no CI job runs them. Run `commands` when you change a Git command in a page or a tutorial's output, and the comparisons when you change how the plugin reads an email.

## Look at the documentation site

[RDoculous](https://rdoculous.setdef.com/) builds [the site](https://dgpatches.setdef.com/docs/) from the pages of trunk and of each minor version from 1.0 on. To build it on your computer, install [podman](https://podman.io/) or [Docker](https://docs.docker.com/get-started/get-docker/), commit your change, and run:

```sh
bundle exec rake "everything[site]"
```

The command builds in a Linux container, on every system, with the release of RDoculous that [.config/rdoculous/Dockerfile](../../.config/rdoculous/Dockerfile) gives, as publishing does. `ruby bin/build-site` does the same without the gems, and `ruby bin/build-site --rdoculous=X.Y.Z` builds with another release of RDoculous. Then open one of these in a browser:

- `tmp/site/index.html`, the list of the versions.
- `tmp/site/latest/index.html`, the pages of the newest release.
- `tmp/site/trunk/index.html`, the pages of your commit.

It builds your commit alone first, and fails at a link that leads nowhere. It also fails when the folder of a version lacks a page for one of the version's Markdown files or its license, or has any other page, such as one of code. RDoculous builds what you've committed, with the settings in [.config/rdoculous/config.kdl](../../.config/rdoculous/config.kdl) as they are on disk. It finds releases by their tags, so a clone without tags has the pages of your commit in `latest/` too. A shallow clone can't be built. [The documentation site](README.md#a-folder-for-each-minor-version) explains the settings.

## Ways to be wrong

A test has passed. These are the ways that it can pass and you can still be wrong.

**The patch came from a stranger.** Discourse skips most validation for a sender with no account, so a spec about a setting that restricts posts passes whatever the setting does. Send the patch from an account.

**Discourse had no limits.** Discourse turns its rate limits off in specs, so a member's patches are all posted at once, whatever the plugin does. Turn the limits on with `RateLimiter.enable`, and freeze the clock.

**Discourse took the same text twice.** In specs, Discourse has 0 for `unique_posts_mins`, and never refuses a post for having the text of another. Set it to 5, as on a forum. Redis goes by the real time, so a text isn't forgotten when you move the frozen clock.

**Everything agrees.** The page, the file, and the saved patch come from one reading of the email, so they agree when that reading is wrong. Compare the file with `git am` of the email. `bin/compare-with-git-am` does that for thousands of invented emails.

**The patches differ.** That can be no difference at all. `git mailinfo` hands over whatever follows a diff, such as a signature, and `git am` ignores it. Compare commits.

**You asked Git, and not the Git you meant.** Versions read some emails differently, and Git 2.43.0 credits some to whatever is in memory. On macOS, the git on your path is a program that looks for Git. It starts others, so it fails where it may start none. The specs use the `git` on your path. Its options can mislead as well: `git mailinfo --encoding=UTF-8` converts nothing, and `-u` converts.

**Discourse had the email first.** Which bytes the plugin gets depends on how the email came. POP3 polling hands the receiver the bytes. Direct delivery converts any that aren't UTF-8 before the receiver sees them, and Discourse converts them before it keeps the email. The plugin trusts the first by its source and its encoding in Ruby, and works out the second from what it saw in `handle_mail`, so a spec that calls the receiver with a string tests neither. Post to `handle_mail` and run the job, or poll a server.

**The posts were made by a spec.** Posts built to look old have the faults that their author thought of. `bin/rehearse-upgrade` has the old version's code make them.

**There was nothing to do.** A script that finds no work exits with 0 unless somebody makes it fail.

**A mutant survived, so you wrote a spec.** See first whether you can delete the code. And when an option seems needed because Discourse's source mentions it, check that Discourse gets that far.

**The run was not the one before it.** Discourse caches compiled Ruby by the folder it came from, and the rehearsal loads this plugin from another folder than the specs do. Where the two share a cache, Discourse doesn't boot.

**Git signed your work.** It puts the committer into some emails it writes, and a wrapper or a hook can choose the committer. Look at what a script is about to keep.

**The email was real.** Then it belongs to whoever wrote it, and neither a public archive nor the need for realism is a license to copy it. Invent one that shows the same thing.

**A mutant died of something else.** A full disk, a busy port, or a folder that two runs share fails every spec, and so kills every mutant. `bin/pym-in-discourse` has another folder for what may fill a disk, and prints how full it is. Each spec makes the folders that it uses, and asks the system for a port.
