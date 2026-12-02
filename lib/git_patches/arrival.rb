# frozen_string_literal: true

require_relative "conversion"

module GitPatches
  # An email as the plugin was given it.
  #
  # bytes: the email, with the bytes and in the encoding that it was given in.
  # source: the way that the email came, as Discourse has it, or nil.
  # delivered: the DeliveredEmails, for an email that came by direct delivery.
  Arrival =
    Data.define(:bytes, :source, :delivered) do
      def initialize(bytes:, source: nil, delivered: nil) = super

      # The bytes that were sent, or nil when nobody knows them, because Discourse may
      # have made these of others, which Git would read as other text. Raises
      # DeliveredEmails::Failed.
      def sent
        return bytes if polled? || !Conversion.possible?(bytes)
        delivered.bytes_of(bytes) if source == :handle_mail
      end

      private

      # Discourse hands on what it reads from a mail server as bytes. What it has
      # converted, or taken out of a queue, is UTF-8.
      def polled? = source == :pop3_poll && bytes.encoding == Encoding::BINARY
    end
end
