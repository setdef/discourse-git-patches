# frozen_string_literal: true

module GitPatches
  # What Discourse does to an email that isn't all UTF-8 before it keeps the
  # email, or hands it on: it makes UTF-8 of every byte, as one of two charsets
  # that it tries, whatever the email declares. It leaves no sign of that. Of an
  # email that is delivered to it, it tries only ISO-8859-1, in which every byte is a
  # letter, so the bytes can be had again.
  module Conversion
    CHARSETS = [Encoding::ISO_8859_1, Encoding::Windows_1252].freeze
    private_constant :CHARSETS

    # Whether Discourse could have made the email of one with other bytes.
    def self.possible?(email)
      !email.ascii_only? && CHARSETS.any? { |charset| from?(charset, email) }
    end

    # bytes: an email as it was delivered to Discourse.
    # Returns the text that Discourse hands on of it.
    def self.text_of(bytes)
      text = utf8(bytes)
      text.valid_encoding? ? text : text.encode(Encoding::UTF_8, Encoding::ISO_8859_1)
    end

    # text: an email that Discourse converted when it was delivered.
    # Returns the bytes that Discourse had, or nil when it makes the text of no others.
    def self.bytes_before(text)
      text = utf8(text)
      bytes = text.encode(Encoding::ISO_8859_1).b
      bytes unless utf8(bytes).valid_encoding?
    rescue EncodingError
      nil
    end

    # Discourse converts no bytes that are UTF-8.
    def self.from?(charset, email)
      !utf8(utf8(email).encode(charset)).valid_encoding?
    rescue EncodingError
      nil
    end

    def self.utf8(bytes) = bytes.dup.force_encoding(Encoding::UTF_8)
    private_class_method :from?, :utf8
  end
end
