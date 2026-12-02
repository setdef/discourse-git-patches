# frozen_string_literal: true

# The sorted sets of Redis, as DiscourseRedis has them, in memory.
class MemoryRedis
  # What Redis raises when it refuses a command.
  class Error < StandardError
  end

  INFINITIES = { "-inf" => -Float::INFINITY, "+inf" => Float::INFINITY, "inf" => Float::INFINITY }

  # The scores of each set's members, and how long each set is kept.
  attr_reader :sets, :seconds

  def initialize
    @sets = {}
    @seconds = {}
  end

  def zadd(key, scored) = scored.each { |score, member| (@sets[key] ||= {})[member] = score }

  def zrank(key, member) = ranked(key).index(member)

  def zrevrange(key, first, last, with_scores:)
    members = ranked(key).reverse[first..last].to_a
    with_scores ? members.map { |member| [member, @sets[key][member]] } : members
  end

  def zremrangebyscore(key, first, last)
    range = bound(first)..bound(last)
    @sets[key].delete_if { |_member, score| range.cover?(score) }
  end

  def expire(key, seconds) = @seconds[key] = seconds

  private

  # Redis reads a bound as a number, or as -inf or +inf, and refuses any other text.
  def bound(value)
    return value if value.is_a?(Numeric)
    INFINITIES.fetch(value.to_s.downcase) { Float(value, exception: false) } ||
      raise(Error, "ERR min or max is not a float")
  end

  def ranked(key)
    scores = @sets.fetch(key, {})
    scores.keys.sort_by { |member| [scores[member], member] }
  end
end
