# frozen_string_literal: true

# Notejot - A simple note-taking application for GNOME
# Ruby Edition - Converted from the original Vala implementation

require 'gtk4'
require 'adwaita'

# Models
require_relative 'notejot/models/tag'
require_relative 'notejot/models/entry'
require_relative 'notejot/models/data_manager'

# Settings
require_relative 'notejot/settings/settings_manager'
require_relative 'notejot/settings/settings_window'

# Services
require_relative 'notejot/services/reminder_service'

# Widgets
require_relative 'notejot/widgets/tag_row'
require_relative 'notejot/widgets/welcome_screen'

# Dialogs
require_relative 'notejot/dialogs/add_tag_dialog'
require_relative 'notejot/dialogs/entry_tags_dialog'
require_relative 'notejot/dialogs/entry_images_dialog'
require_relative 'notejot/dialogs/entry_location_dialog'

# Views
require_relative 'notejot/views/sidebar'
require_relative 'notejot/views/entries_view'
require_relative 'notejot/views/entry_editor_view'
require_relative 'notejot/views/empty_state_view'
require_relative 'notejot/views/deleted_empty_state_view'
require_relative 'notejot/views/insights_view'
require_relative 'notejot/views/places_view'

# Main application
require_relative 'notejot/window'
require_relative 'notejot/application'

module Notejot
  VERSION = '4.0.0'
end
