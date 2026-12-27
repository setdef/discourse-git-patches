# frozen_string_literal: true

require "digest"

module GitPatches
  # Prepended to Post. Discourse refuses a post when the same member has made one with its
  # key in the last minutes. It makes the key of the member and the post's text, which for a
  # patch is the commit message alone. A second version often has the same message, so the
  # key of a patch's post has its changes too.
  module PostExtension
    # Discourse asks for the key as it makes a post, and stores it right after. It asks again
    # whenever a post changes. A look for a patch would then be one more query, and the key
    # of the text will do, since Discourse never stores that one for a patch's post.
    def unique_post_key
      contents = SavedPatch.contents_of(self) if new_record? || previously_new_record?
      contents ? "#{super}-#{Digest::SHA256.hexdigest(contents)}" : super
    end
  end
end
