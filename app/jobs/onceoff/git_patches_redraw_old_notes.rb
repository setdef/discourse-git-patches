# frozen_string_literal: true

module Jobs
  # Cooks again each post that v0.1.0 or v0.1.1 drew a note under, with a link to
  # a patch file that the forum no longer serves, and that has no saved patch.
  # Discourse runs it once, after an upgrade, when the plugin is on: until then,
  # it isn't counted as run. It changes no post's text and records no edit.
  class GitPatchesRedrawOldNotes < ::Jobs::Onceoff
    # How v0.1.0 and v0.1.1 started the note in a post's cooked HTML. This version
    # starts its own note so too, but only under a post with a saved patch.
    OLD_NOTE = '<p class="git-patches-apply">'

    def execute(args)
      super if SiteSetting.git_patches_enabled
    end

    def execute_onceoff(_args)
      posts.find_each(&:rebake!)
    end

    private

    # Those versions drew the note only under posts made from email, deleted ones
    # included.
    def posts
      Post
        .with_deleted
        .where(via_email: true)
        .where("cooked LIKE ?", "%#{OLD_NOTE}%")
        .where.not(id: GitPatches::SavedPatch.fields.select(:post_id))
    end
  end
end
