# frozen_string_literal: true

module GitPatches
  # The person a patch credits: the name and address of an RFC 5322 mailbox,
  # such as `Ada Example <ada@example.com>`.
  Author =
    Data.define(:name, :address) do
      def self.parse(mailbox)
        text = mailbox.to_s.strip
        if (angle = text.match(/\A(?<display>.*)<(?<address>[^<>]*)>\z/m))
          new(name: unquote(angle[:display].strip), address: angle[:address].strip)
        elsif (comment = text.match(/\A(?<address>\S+)\s*\((?<name>.*)\)\z/m))
          new(name: comment[:name].strip, address: comment[:address])
        else
          new(name: "", address: text)
        end
      end

      def self.unquote(display)
        return display unless display.start_with?('"') && display.end_with?('"')
        display[1...-1].gsub(/\\(.)/, '\1')
      end
      private_class_method :unquote

      SPECIALS = /[()<>\[\]:;@\\,."]/

      def named? = !name.empty?

      def to_s
        return address unless named?
        display = name.match?(SPECIALS) ? %("#{name.gsub(/(["\\])/, '\\\\\1')}") : name
        "#{display} <#{address}>"
      end
    end
end
