# frozen_string_literal: true

module GitPatches
  # A patch as it arrived in an email.
  #
  # patch: the Patch. When it can't be offered, only its commit message is for
  # people to see.
  # problem: what keeps the patch from being offered, as Problem says, or nil.
  # error: the error that the problem comes from, when the fault is the server's.
  EmailedPatch =
    Data.define(:patch, :problem, :error) do
      def initialize(patch:, problem: nil, error: nil) = super

      # The patch, when nothing keeps it from being offered.
      def offered = (patch unless problem)
    end
end
