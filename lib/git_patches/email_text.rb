# frozen_string_literal: true

module GitPatches
  # The decoded parts of an email that the plugin reads: three headers and the
  # plain-text body. Header values are decoded text, such as
  # `Zoë Example <zoe@example.com>` for `From`.
  EmailText = Data.define(:from, :date, :subject, :body)
end
