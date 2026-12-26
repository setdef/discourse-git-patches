# frozen_string_literal: true

module Jobs
  # Has Discourse receive the patches that have waited long enough. Discourse runs it each
  # minute, so that none is forgotten when the forum stops. It's also queued for the time
  # that a limit is over. It runs while the plugin is off as well, for those that wait then.
  class GitPatchesReceiveWaiting < ::Jobs::Scheduled
    every 1.minute
    sidekiq_options retry: false

    def execute(_args)
      GitPatches::WaitingEmail.receive_due
    end
  end
end
