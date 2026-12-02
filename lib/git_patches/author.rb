# frozen_string_literal: true

module GitPatches
  # The person a patch credits. The name is empty when `git am` would record the
  # address in its place.
  Author =
    Data.define(:name, :address) do
      # name, address: as Git reads them. It reads the address as the name of an
      # author who has none.
      def self.of(name, address) = new(name: name == address ? "" : name, address: address)

      SPECIALS = /[()<>\[\]:;@\\,."]/

      # What Git reads otherwise in an address than it is written.
      QUOTING = /["\\(]/

      def named? = !name.empty?

      # Whether Git reads an address.
      def addressed? = address.match?(/\S/)

      # The author as a mailbox that git am reads as this name and address.
      def to_s = address.include?("@") ? mailbox : "#{name} <#{address}>".lstrip

      private

      def mailbox
        text = address.match?(QUOTING) ? quote(address) : address
        named? ? "#{display} <#{text}>" : text
      end

      # Git takes a pair of parentheses off the ends of a name.
      def display
        text = name.match?(/\A\(.*\)\z/) ? "(#{name})" : name
        text.match?(SPECIALS) ? quote(text) : text
      end

      def quote(text) = %("#{text.gsub(/(["\\])/, '\\\\\1')}")
    end
end
