# frozen_string_literal: true

module Jobs
  # Cooks every post with a saved patch again, for a setting that changes what
  # Discourse draws under them.
  class GitPatchesRedraw < ::Jobs::Base
    sidekiq_options queue: "low"

    def execute(_args)
      GitPatches::SavedPatch.each_post(&:rebake!)
    end
  end
end
