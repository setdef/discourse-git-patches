# frozen_string_literal: true

module GitPatches
  # What Discourse puts in the emails it sends that only their reader may have:
  # the key of a link that unsubscribes them, and the key of an address that
  # posts as them. A reply that quotes such an email has them too, and
  # Discourse trims them away.
  #
  # A mail program can rewrite, wrap, and quote the link and the address, but it
  # leaves the hexadecimal digits of the key in order. So this looks for the
  # forum's keys, and not for links and addresses.
  module ForumSecrets
    # The bytes that a mail program can put inside a key: line breaks, quote marks, and
    # those of characters with no width, in any character set.
    NOISE = "\0- >|\x7F-\xFF".b.freeze
    REPLY_KEY_LENGTH = 32
    UNSUBSCRIBE_KEY_LENGTH = 64

    # The most places where a key could start to look at. No one wrote more than that.
    LIMIT = 500_000
    BATCH = 10_000

    # Whether the patch has one, or has too many texts that could be one.
    def self.in?(patch)
      parts = [patch.author.to_s, patch.date, patch.subject, patch.message, patch.changes]
      text = parts.map(&:b).join.delete(NOISE).downcase
      key_in?(text, REPLY_KEY_LENGTH, ::PostReplyKey, :reply_key) ||
        key_in?(text, UNSUBSCRIBE_KEY_LENGTH, ::UnsubscribeKey, :key)
    end

    # Digits that come before or after a key, such as those of %2F, are in one run
    # with it, so this looks at each place in a run that a key could start.
    def self.key_in?(text, length, keys, column)
      runs = text.scan(/\h{#{length},}/).uniq
      return true if runs.sum { |run| run.size - length + 1 } > LIMIT
      # Stryker disable next-line ArithmeticOperator: a start past the last gives a shorter text, which is no key
      texts = runs.flat_map { |run| (0..run.size - length).map { |start| run[start, length] } }
      texts.each_slice(BATCH).any? { |batch| keys.exists?(column => batch) }
    end
    private_class_method :key_in?
  end
end
