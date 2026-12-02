# frozen_string_literal: true

require_relative "git_program"
require_relative "git_reading"

module GitPatches
  # An email, as the programs that `git am` reads email with read it.
  class GitEmail
    # Git reads no email in it, or more than one.
    class Unreadable < StandardError
    end

    # bytes: the email.
    # folder: the path of a folder to make, where Git's files are.
    def initialize(bytes, folder:, program: GitProgram.new)
      @bytes = bytes
      @folder = folder
      @program = program
    end

    # What Git reads. Raises Unreadable, or GitProgram::Failed.
    def reading = @reading ||= mailinfo

    # The subject before Git takes `Re:` and `[PATCH 2/3]` off it.
    def sent_subject = @sent_subject ||= mailinfo("-k").subject

    # Whether all that Git reads but the changes is UTF-8.
    def text? = reading.text? && sent_subject.valid_encoding?

    private

    def mailinfo(*options)
      info = git("mailinfo", "-u", *options, "message", "changes", input: split)
      message, changes = %w[message changes].map { |name| File.binread(path(name)) }
      raise Unreadable, "Git reads no patch in it" if changes.empty?
      GitReading.of(info: info, message: message, changes: changes)
    rescue SystemCallError => e
      raise GitProgram::Failed, e.message
    end

    # The file that Git writes the email in.
    def split
      @split ||=
        begin
          Dir.mkdir(@folder)
          File.binwrite(path("email"), @bytes)
          count = Integer(git("mailsplit", "-b", "-o.", input: path("email")), 10, exception: false)
          raise GitProgram::Failed, "git mailsplit gave no number" unless count
          raise Unreadable, "Git reads #{count} emails in it" unless count == 1
          path("0001")
        end
    end

    def git(*arguments, input:)
      @program.run(*arguments, folder: @folder, input: input)
    rescue GitProgram::Refused => e
      raise Unreadable, e.message
    end

    def path(name) = File.join(@folder, name)
  end
end
