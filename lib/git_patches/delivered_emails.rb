# frozen_string_literal: true

require "digest"
require_relative "conversion"

module GitPatches
  # How the emails that Discourse could have made of others were delivered to it. By the
  # time that Discourse receives an email it has only the text that it made of the
  # email, which is the text of two: one that is that text, and one that it converted.
  #
  # It keeps a digest of each text, the way that its email was delivered, and when. It
  # may have forgotten an email. Then nobody knows how the email was delivered.
  class DeliveredEmails
    # What is known can't be read.
    class Failed < StandardError
    end

    # The most that it remembers, and for how many seconds. Discourse keeps an email in
    # Redis until it receives it, so these wait there too.
    LIMIT = 10_000
    SECONDS = 3 * 24 * 60 * 60
    KEY = "git_patches_delivered_emails"
    UNCHANGED = "unchanged"
    CONVERTED = "converted"
    private_constant :KEY, :UNCHANGED, :CONVERTED

    # redis: a DiscourseRedis.
    # limit: in place of LIMIT.
    def initialize(redis, limit: LIMIT)
      @redis = redis
      @limit = limit
    end

    # bytes: an email as it was delivered.
    def add(bytes)
      text = Conversion.text_of(bytes)
      return unless Conversion.possible?(text)
      remember(text, [text.b == bytes.b ? UNCHANGED : CONVERTED])
      remember(text, ways_of(text))
      forget
    end

    # text: an email, as Discourse hands it on.
    # Returns the email as it was delivered, or nil when nobody knows that, as when two
    # emails were delivered that Discourse made this text of. Raises Failed.
    def bytes_of(text)
      case ways_of(text)
      in [UNCHANGED]
        text
      in [CONVERTED]
        Conversion.bytes_before(text)
      else
        nil
      end
    rescue StandardError => e
      raise Failed, e.message
    end

    private

    def ways_of(text)
      [UNCHANGED, CONVERTED].reject { |way| @redis.zrank(KEY, member(text, way)).nil? }
    end

    # All that is known of a text was learned at one time, so that it's forgotten at one.
    def remember(text, ways)
      now = Time.now.to_f
      @redis.zadd(KEY, ways.map { |way| [now, member(text, way)] })
    end

    def forget
      surplus = @redis.zrevrange(KEY, @limit, @limit, with_scores: true).map(&:last)
      @redis.zremrangebyscore(KEY, "-inf", [Time.now.to_f - SECONDS, *surplus].max)
      @redis.expire(KEY, SECONDS)
    end

    def member(text, way) = "#{Digest::SHA256.hexdigest(text)} #{way}"
  end
end
