# frozen_string_literal: true

module GitPatches
  # RFC 2047 encoded words in the value of an email header, such as
  # `=?UTF-8?Q?Zo=C3=AB?=`.
  module EncodedWords
    # What Git reads otherwise in a header than it is written: an encoded word, a
    # line break, and spaces at either end.
    READ_OTHERWISE = /=\?|[\r\n]|\A[ \t]|[ \t]\z/
    private_constant :READ_OTHERWISE

    # ascii: whether all of it has to be ASCII.
    # Returns the value on one line, in a form that Git reads as the value.
    def self.protect(value, ascii:)
      encoded = value.match?(READ_OTHERWISE) || (ascii && !value.ascii_only?)
      encoded ? "=?UTF-8?Q?#{escape(value)}?=" : value
    end

    def self.escape(value)
      value.b.gsub(/[^A-Za-z0-9]/) { |byte| format("=%02X", byte.ord) }
    end
    private_class_method :escape
  end
end
