# frozen_string_literal: true

module ::GitPatches
  class Engine < ::Rails::Engine
    engine_name PLUGIN_NAME
    isolate_namespace GitPatches
  end
end
