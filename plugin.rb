# frozen_string_literal: true

# name: discourse-git-patches
# about: Posts emails in git format-patch form whole, with the diff in a code block, and offers each patch as a file for git am.
# version: 0.1.1
# authors: setdef
# url: https://github.com/setdef/discourse-git-patches

enabled_site_setting :git_patches_enabled

module ::GitPatches
  PLUGIN_NAME = "discourse-git-patches"
end

require_relative "lib/git_patches/engine"
require_relative "lib/git_patches/patch"
require_relative "lib/git_patches/patch_post"
require_relative "lib/git_patches/patch_file"
require_relative "lib/git_patches/apply_note"

after_initialize do
  require_relative "lib/git_patches/sandbox"
  require_relative "lib/git_patches/mail_reader"
  require_relative "lib/git_patches/receiver_extension"

  GitPatches::GitProgram.runner = GitPatches::Sandbox.new if GitPatches::Sandbox.supported?

  reloadable_patch { ::Email::Receiver.prepend(GitPatches::ReceiverExtension) }

  on(:post_process_cooked) do |doc, post|
    next unless SiteSetting.git_patches_enabled && SiteSetting.git_patches_serve_files
    next unless post.via_email? && GitPatches::MailReader.patch(post.raw_email)

    url = "#{Discourse.base_url}/git-patches/#{post.id}.patch"
    note = GitPatches::ApplyNote.new(url, label: I18n.t("git_patches.file"))
    doc.add_child(note.to_html)
  end
end
