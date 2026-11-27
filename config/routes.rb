# frozen_string_literal: true

GitPatches::Engine.routes.draw do
  get "/:post_id.patch" => "patches#show", :constraints => { post_id: /\d+/ }, :format => false
end

Discourse::Application.routes.draw { mount ::GitPatches::Engine, at: "git-patches" }
