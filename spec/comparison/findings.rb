# frozen_string_literal: true

# What a comparison of emails with git am has found, and what it says at its end. The
# last line starts with Verdict, and tells a disagreement from anything else that stops
# a comparison.
class Findings
  # The most emails that a verdict lists: an issue has to have room for it.
  LISTED = 5_000

  DIFFERENT = "offered, and DIFFERENT"

  # What the plugin says of a patch when Git crashes, hangs, or can't write. A slow
  # computer would else compare fewer patches than a fast one, and pass.
  GIT_FAILED = "not offered: git"

  # Git failed as the plugin read an email.
  class GitFailed < StandardError
  end

  # numbers: the emails to compare.
  # again: the command that compares one of them again, with NUMBER for its number.
  # out: where it writes.
  def initialize(numbers, again:, out: $stdout)
    @numbers = numbers
    @again = again
    @out = out
    @counts = Hash.new(0)
    @different = []
  end

  # Yields the number of each email, and takes from the block the way that it came, its
  # bytes, and what became of it. Then says what it found, however it ends, and returns
  # the exit status: 0 when every offered patch is as git am has it, 1 when one differs,
  # and 2 when there is no verdict. What isn't a StandardError, as the signal that stops
  # it, goes on up.
  def gather
    @numbers.each { |number| add(number, *yield(number)) }
    status
  rescue StandardError => e
    @out.puts e.full_message(highlight: false)
    stopped = e
    status(stopped)
  ensure
    report(stopped || $!)
  end

  private

  def add(number, way, bytes, outcome)
    raise GitFailed, "on email #{number}" if outcome == GIT_FAILED
    @counts[outcome] += 1
    @different << [number, way, bytes] if outcome == DIFFERENT
  end

  def compared = @counts.values.sum

  def applied? = @counts.keys.grep(/the same/).any?

  def status(stopped = nil)
    return 1 if @different.any?
    stopped || !applied? ? 2 : 0
  end

  def report(stopped)
    @out.puts
    @counts.sort.each { |outcome, count| @out.puts "#{count.to_s.rjust(6)} #{outcome}" }
    @different.each { |email| show(*email) }
    @out.puts "", "To compare one of them again:", @again if @different.any?
    @out.puts "", "Verdict after #{compared} of #{@numbers.size} emails: #{verdict(stopped)}"
    @out.flush
  end

  def show(number, way, bytes)
    @out.puts "", "== #{number}, #{way}", bytes.inspect.gsub("\\n", "\n")
  end

  def verdict(stopped)
    return interrupted(stopped) if stopped
    return "#{differing} from git am: #{numbers_listed}" if @different.any?
    return "no offered patch differs from git am." if applied?
    "none is offered and applied, so nothing was compared."
  end

  def interrupted(error)
    stopped = "stopped by #{error.class}: #{error.message.split.join(" ")}"
    return "#{stopped}, not by a disagreement. None differed so far." if @different.empty?
    "#{stopped}, and #{differing} from git am: #{numbers_listed}"
  end

  def differing = "#{@different.size} #{@different.size == 1 ? "differs" : "differ"}"

  def numbers_listed
    numbers = @different.first(LISTED).map(&:first).join(" ")
    more = @different.size - LISTED
    more.positive? ? "#{numbers} and #{more} more, which are above" : numbers
  end
end
