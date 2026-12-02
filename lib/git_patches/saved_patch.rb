# frozen_string_literal: true

require_relative "kept_changes"

module GitPatches
  # The patch that arrived with a post, which Discourse keeps apart from the
  # post's text, as an attachment is. Nothing edits it. It goes where the post
  # goes, and outlasts the email it came in.
  module SavedPatch
    FIELD = "git_patch"

    # The most bytes of a patch to keep, which Discourse keeps in a custom field.
    LIMIT = 10_000_000

    # What Discourse keeps of the patch.
    def self.dump(patch)
      values = patch.to_h.except(:author, :changes).transform_keys(&:to_s)
      author = { "name" => patch.author.name, "address" => patch.author.address }
      values.merge(KeptChanges.dump(patch.changes), author)
    end

    # Returns the reason that the patch of an EmailedPatch isn't offered, or nil.
    def self.problem_with(emailed)
      emailed.problem || (:size if dump(emailed.patch).to_json.bytesize > LIMIT)
    end

    # Returns the post's Patch, or nil, as when its author has deleted the post.
    def self.of(post)
      values = post.custom_fields[FIELD]
      return if values.blank? || post.user_deleted
      author = Author.new(name: values["name"], address: values["address"])
      text = Patch.members.without(:author, :changes).index_with { |name| values[name.to_s] }
      Patch.new(author: author, changes: KeptChanges.load(values), **text)
    end
  end
end
