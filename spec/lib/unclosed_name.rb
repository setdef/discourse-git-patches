# frozen_string_literal: true

require "open3"
require "tmpdir"
require_relative "quick_git"

# Asks the Git that runs here about a name with a parenthesis or a quotation mark that
# nothing closes. Git 2.43.0 reads past the end of such a name, so git am credits it to
# whatever is in memory there.
module UnclosedName
  NAMES = ["(Ivo", '"(Ivo"', '"Ivo \"(Ivo\""', '"Ivo'].freeze

  # How many times to ask, each with other bytes in memory that nobody has written in,
  # where the C library can do that, as glibc's and macOS's can.
  TIMES = 25

  # Returns what Git reads as the author of an email from each name, by the name: one
  # thing, unless it reads past the end.
  def self.read
    Dir.mktmpdir do |folder|
      NAMES.to_h { |name| [name, (1..TIMES).map { |time| author_of(name, time, folder) }.uniq] }
    end
  end

  # Whether Git reads past the end of any, in a reading that read returned, or in a new one.
  def self.read_past?(reading = read) =
    reading.values.any? { |authors| authors != authors.first(1).compact }

  def self.author_of(name, time, folder)
    memory = { "MALLOC_PERTURB_" => (time * 10).to_s, "MallocPreScribble" => "1" }
    # Memory is used again when it's of the size that a program freed.
    long = "X-Long: #{"S" * 100 * time}\n"
    email =
      "From: #{name} <ivo@example.com>\n#{long}Subject: [PATCH] Mend\n\nWhy\n---\ndiff --git a/a b/a\n"
    command = %w[git mailinfo message changes]
    output, = Open3.capture2(memory, *command, stdin_data: email, chdir: folder, binmode: true)
    output[/^Author: (.*)$/n, 1]
  end
  private_class_method :author_of
end
