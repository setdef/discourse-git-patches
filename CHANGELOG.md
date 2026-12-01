# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Changed

- **Discourse 2026.12.0-latest is the version that the plugin supports.** For v0.1.1, it was 2026.11.0-latest.
- `git_patches_public_download` is named `git_patches_serve_files`, and keeps its value. The note's link reads "Patch file", and opens the file as plain text.
- The command under a post is `curl -fsSL … | git am`. With `-f`, `curl` passes nothing to `git am` when the forum answers with an error, where `git am` used to stop halfway on the error page.

### Fixed

- The link under a post opens the patch file. Discourse's app used to look for a page of the forum at that address.
- A patch file on a forum for members only answers 404 to a visitor, instead of sending `git am` the login page.

[Unreleased]: https://github.com/setdef/discourse-git-patches/compare/v0.1.1...HEAD
