# frozen_string_literal: true

module Jobs
  # Saves the patches of the posts that v0.1.0 and v0.1.1 made, and takes their
  # diffs out of their text. Discourse runs it once, after an upgrade, when the
  # plugin is on to draw the diffs: until then, it isn't counted as run. It leaves
  # every other post, so it publishes nothing that those versions didn't.
  class GitPatchesSavePostedDiffs < ::Jobs::Onceoff
    def execute(args)
      super if SiteSetting.git_patches_enabled
    end

    def execute_onceoff(_args)
      backfill = GitPatches::Backfill.new
      backfill.each do |post, patch|
        backfill.save(post, patch) if backfill.posted_whole?(post, patch)
      end
    end
  end
end
