# frozen_string_literal: true

# name: discourse-git-patches
# about: Posts emails in git format-patch form whole, with the diff in a code block, and offers each patch as a file for git am.
# version: 1.0.0
# authors: setdef
# url: https://github.com/setdef/discourse-git-patches

enabled_site_setting :git_patches_enabled

module ::GitPatches
  PLUGIN_NAME = "discourse-git-patches"
end

require_relative "lib/git_patches/engine"
require_relative "lib/git_patches/patch"
require_relative "lib/git_patches/post_text"
require_relative "lib/git_patches/patch_view"
require_relative "lib/git_patches/patch_file"
require_relative "lib/git_patches/apply_note"

after_initialize do
  require_relative "lib/git_patches/forum_secrets"
  require_relative "lib/git_patches/sandbox"
  require_relative "lib/git_patches/mail_reader"
  require_relative "lib/git_patches/saved_patch"
  require_relative "lib/git_patches/drawn_patch"
  require_relative "lib/git_patches/backfill"
  require_relative "lib/git_patches/receiver_extension"
  require_relative "lib/git_patches/delivery_extension"
  require_relative "lib/git_patches/post_extension"

  require_relative "app/services/problem_check/git_patches_unchecked_senders"
  require_relative "app/services/problem_check/git_patches_mirror_skips_sender_check"
  require_relative "app/jobs/onceoff/git_patches_save_posted_diffs"
  require_relative "app/jobs/onceoff/git_patches_redraw_old_notes"
  require_relative "app/jobs/onceoff/git_patches_rewrite_moved_messages"
  require_relative "app/jobs/regular/git_patches_redraw"
  require_relative "app/jobs/regular/git_patches_answer"
  require_relative "app/jobs/scheduled/git_patches_receive_waiting"

  register_problem_check ProblemCheck::GitPatchesUncheckedSenders
  register_problem_check ProblemCheck::GitPatchesMirrorSkipsSenderCheck

  GitPatches::GitProgram.runner = GitPatches::Sandbox.new if GitPatches::Sandbox.supported?

  reloadable_patch do
    ::Email::Receiver.prepend(GitPatches::ReceiverExtension)
    ::Admin::EmailController.prepend(GitPatches::DeliveryExtension)
    ::Post.prepend(GitPatches::PostExtension)
  end

  register_post_custom_field_type(GitPatches::SavedPatch::FIELD, :json)

  # Discourse keeps these of a post that waits for a moderator to approve it.
  NewPostManager.add_plugin_payload_attribute(:custom_fields)

  Plugin::Filter.register(:after_post_cook) do |post, cooked|
    GitPatches::DrawnPatch.add_to(post, cooked)
  end

  on_enabled_change { Jobs.enqueue(:git_patches_redraw) }

  on(:site_setting_changed) do |name, _old, _new|
    Jobs.enqueue(:git_patches_redraw) if name == :git_patches_serve_files
  end

  on(:user_anonymized) { |event| GitPatches::SavedPatch.anonymize(event[:user]) }
end
