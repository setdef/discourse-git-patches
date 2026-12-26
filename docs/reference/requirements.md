# Requirements

| What | Version | Notes |
| - | - | - |
| Discourse | 2027.1.0-latest or later | On a server that you run |
| Git, on the forum's server | 2.47 or later | Discourse's Docker image has it. |
| Linux with Landlock, on the forum's server | 5.13 or later | Optional. With it, Git runs in the sandbox that Discourse runs image programs in. Without it, Git runs with the rights of Discourse, within limits on its time and output, and Discourse's dashboard warns that Landlock is missing. |

To take patches, a forum also needs incoming email.

To apply patches, a person needs `curl`, and Git 2.39.2 or later. Older versions can write files outside the clone when they apply a patch that was made to do so (CVE-2023-23946).

## Older versions of Discourse

A forum with an older Discourse has to stay on an older version of the plugin:

| Discourse | Version of the plugin |
| - | - |
| 2026.12.0-latest | v0.2.1 |
| 2026.11.0-latest | v0.1.1 |

Choose that version yourself, in the plugin's line in `app.yml`. The install command clones a tag, and Discourse builds with whatever version the line has, even one that doesn't work with it.

Only a clone that follows a branch is different. For one, Discourse reads the plugin's file `.discourse-compatibility` when you rebuild the forum, and checks out the commit that the file lists for its version.
