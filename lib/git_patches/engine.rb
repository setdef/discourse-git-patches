# frozen_string_literal: true

module ::GitPatches
  class Engine < ::Rails::Engine
    isolate_namespace GitPatches
    # Discourse loads the plugin's lib/tasks itself, and the engine would load them again.
    paths["lib/tasks"] = []
  end
end
