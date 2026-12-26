# frozen_string_literal: true

module ::GitPatches
  class Engine < ::Rails::Engine
    isolate_namespace GitPatches
    # Discourse loads the plugin's lib/tasks itself, and the engine would load them again.
    # pym permit next-line ArrayDeclaration: nor does it load any from a folder that doesn't exist
    paths["lib/tasks"] = []
  end
end
