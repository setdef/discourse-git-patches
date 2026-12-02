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

    # What Discourse keeps of an EmailedPatch: the patch, or the reason that it
    # isn't offered, and nothing of it.
    def self.dump_emailed(emailed)
      problem = problem_with(emailed)
      problem ? { "problem" => problem.to_s } : dump(emailed.patch)
    end

    # Returns the reason that the patch of an EmailedPatch isn't offered, or nil.
    def self.problem_with(emailed)
      emailed.problem || (:size if dump(emailed.patch).to_json.bytesize > LIMIT)
    end

    # Returns the reason that the post's patch isn't offered, or nil.
    def self.problem_of(post) = (post.custom_fields[FIELD] || {})["problem"]

    # Returns the post's Patch, or nil, as when its author has deleted the post.
    def self.of(post)
      values = post.custom_fields[FIELD]
      return if values.blank? || values.key?("problem") || post.user_deleted
      author = Author.new(name: values["name"], address: values["address"])
      text = Patch.members.without(:author, :changes).index_with { |name| values[name.to_s] }
      Patch.new(author: author, changes: KeptChanges.load(values), **text)
    end
  end
end
