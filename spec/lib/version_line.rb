# frozen_string_literal: true

# The line that states the version in a file, as one entry of .config/cutter.yml
# gives it: the file's path, and the literal text before the version and after it.
#
# This class reads such an entry as Cutter does, after its guide "Check a version
# file", because a check before a push can't ask Cutter: it isn't a gem to load,
# and its command line is a separate program that no other such check needs.
# It knows the one form of entry that this project lists, so that nobody has to
# follow what Cutter does with its other forms.
class VersionLine
  KEYS = %w[path before after].freeze
  ONE_LINE = /\A[^\r\n]*\z/
  # A version that Cutter can compare with the next one: three numbers, or a
  # pre-release as Cutter writes it.
  NUMBER = "(?:0|[1-9][0-9]*)"
  READABLE = /\A#{NUMBER}\.#{NUMBER}\.#{NUMBER}(?:-beta\.#{NUMBER})?\z/

  # Returns the line that the entry gives, or nil for an entry of another form.
  def self.of(entry)
    return unless entry.is_a?(Hash) && entry.size == KEYS.size
    texts = entry.values_at(*KEYS)
    new(*texts) if texts.grep(ONE_LINE).size == KEYS.size
  end

  def self.readable?(version) = READABLE.match?(version.to_s)

  attr_reader :path

  # after: the text right after the version, or an empty one where the version ends
  # its line.
  def initialize(path, before, after)
    @path = path
    @before = before
    @after = after
    ending = after.empty? ? "\\r?$" : Regexp.escape(after.b)
    start = before.empty? ? "^" : Regexp.escape(before.b)
    @pattern = Regexp.new("#{start}(?!#{ending})([0-9][0-9A-Za-z.+-]*?)#{ending}".b)
  end

  # Returns what the first such line of the text states as the version, or nil.
  def stated(text) = text.b[@pattern, 1]

  # Returns the line with the version in it, for a person to read.
  def example(version)
    "`#{@before}#{version}#{@after}`#{" at the end of a line" if @after.empty?}"
  end
end
