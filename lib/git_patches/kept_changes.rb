# frozen_string_literal: true

module GitPatches
  # The bytes of a patch's changes in the values that Discourse keeps in JSON: as
  # text, where they are text that it keeps unchanged, and otherwise in Base64, under
  # another name.
  module KeptChanges
    TEXT = "changes"
    BASE64 = "changes_base64"
    private_constant :TEXT, :BASE64

    # changes: the bytes.
    # Returns the one value that has them, under its name.
    def self.dump(changes)
      text = changes.dup.force_encoding(Encoding::UTF_8)
      text?(text) ? { TEXT => text } : { BASE64 => [changes].pack("m0") }
    end

    # values: what Discourse keeps, with other names in it.
    # Returns the bytes.
    def self.load(values)
      encoded = values[BASE64]
      encoded ? encoded.unpack1("m0") : values[TEXT].b
    end

    # Postgres reads no JSON that has a NUL.
    def self.text?(text) = text.valid_encoding? && !text.include?("\0")
    private_class_method :text?
  end
end
