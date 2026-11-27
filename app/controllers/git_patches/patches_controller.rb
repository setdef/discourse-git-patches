# frozen_string_literal: true

module ::GitPatches
  # Serves the patch a post was made from as a file for git am, to anyone who
  # can see the post. It builds the file from the post's raw email each time.
  class PatchesController < ::ApplicationController
    requires_plugin PLUGIN_NAME

    skip_before_action :check_xhr, :preload_json

    def show
      raise Discourse::NotFound unless SiteSetting.git_patches_public_download

      post = Post.find_by(id: params[:post_id])
      raise Discourse::NotFound unless post&.via_email? && guardian.can_see?(post)

      patch = MailReader.patch(post.raw_email)
      raise Discourse::NotFound unless patch

      send_data PatchFile.new(patch).to_s,
                type: "text/plain; charset=utf-8",
                disposition: "inline",
                filename: "#{post.id}.patch"
    end
  end
end
