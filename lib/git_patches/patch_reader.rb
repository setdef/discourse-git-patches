# frozen_string_literal: true

require "tmpdir"
require_relative "emailed_patch"
require_relative "git_email"
require_relative "patch"
require_relative "patch_file"
require_relative "safety"

module GitPatches
  # Reads the patch in an email with Git, and has Git read the patch file that the
  # forum would serve. The patch is offered only when Git reads the same in both.
  class PatchReader
    # The most bytes of an email to read. A patch that Discourse can keep takes fewer,
    # in any encoding.
    LIMIT = 32 * 1024 * 1024

    # message: the commit message, for when Git can't read the email.
    def initialize(message, program: GitProgram.new)
      @message = message
      @program = program
    end

    # email: the bytes of an email that has a patch in it.
    # Returns an EmailedPatch.
    #
    # Both readings are in one folder until the end. When the disk is too full for
    # Git, which doesn't notice, there is no room for the patch file.
    def read(email)
      return unread(:size) if email.bytesize > LIMIT
      Dir.mktmpdir { |folder| check(email, folder) }
    rescue GitEmail::Unreadable
      unread(:unreadable)
    rescue GitProgram::Failed, SystemCallError => e
      unread(:git, error: e)
    end

    # Returns the EmailedPatch of an email that isn't read.
    def unread(problem, **error)
      EmailedPatch.new(patch: Patch.unread(@message), problem: problem, **error)
    end

    private

    def check(email, folder)
      sent = git_email(email, folder, "email")
      patch = Patch.of(sent.reading, subject: sent.sent_subject)
      problem = :charset unless sent.text?
      problem ||= Safety.problem(patch) || difference(sent, patch, folder)
      EmailedPatch.new(patch: patch, problem: problem)
    end

    def difference(sent, patch, folder)
      file = git_email(PatchFile.new(patch).to_s, folder, "file")
      :file unless file.reading == sent.reading
    end

    def git_email(bytes, folder, name)
      GitEmail.new(bytes, folder: File.join(folder, name), program: @program)
    end
  end
end
