# frozen_string_literal: true

module GitPatches
  # What keeps a patch that Git reads from being offered, whoever sent it.
  module Safety
    # Characters that some terminals obey when git am, or a Git viewer, prints them.
    CONTROL = /[\u0000-\u0008\u000B-\u001F\u007F-\u009F]/
    private_constant :CONTROL

    # Returns :author or :characters, or nil when nothing does.
    def self.problem(patch)
      return :author unless patch.author.addressed?
      :characters if unsafe?(patch)
    end

    def self.unsafe?(patch)
      [patch.author.to_s, patch.date, patch.subject, patch.message].any?(CONTROL)
    end
    private_class_method :unsafe?
  end
end
