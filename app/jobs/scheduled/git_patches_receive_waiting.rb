# frozen_string_literal: true

module Jobs
  # Has Discourse receive the patches that have waited long enough. Discourse runs it each
  # minute, so that none is forgotten when the forum stops. It's also queued for the time
  # that a limit is over. One runs at a time, since a second would take the record that
  # Discourse has of an email from under the first. It runs while the plugin is off as
  # well, for those that wait then.
  class GitPatchesReceiveWaiting < ::Jobs::Scheduled
    every 1.minute
    cluster_concurrency 1

    def execute(_args)
      GitPatches::WaitingEmail.receive_due
    end
  end
end
