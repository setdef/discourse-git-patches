# frozen_string_literal: true

module Jobs
  # Gives each post with a saved patch, whose text is still the commit message as
  # v0.1.0 posted it, the text of a new post of its patch, which Discourse shows
  # as it was sent. v0.2.0 left such text when it moved a diff out of a post.
  # Discourse runs it once, after an upgrade, when the plugin is on: until then,
  # it isn't counted as run. It records no edit.
  class GitPatchesRewriteMovedMessages < ::Jobs::Onceoff
    def execute(args)
      super if SiteSetting.git_patches_enabled
    end

    def execute_onceoff(_args)
      backfill = GitPatches::Backfill.new
      GitPatches::SavedPatch.each_post do |post|
        patch = GitPatches::SavedPatch.of(post)
        backfill.rewrite_message(post, patch) if patch
      end
    end
  end
end
