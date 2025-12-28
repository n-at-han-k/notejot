# Notejot - Ruby Edition

A lightweight GNOME note-taking application, converted from the original Vala implementation to Ruby.

## Requirements

- Ruby 3.0+
- GTK4
- Libadwaita
- Ruby-GNOME bindings (gtk4, adwaita gems)

### Installing dependencies on Fedora/RHEL:

```bash
sudo dnf install ruby ruby-devel gtk4-devel libadwaita-devel
```

### Installing dependencies on Ubuntu/Debian:

```bash
sudo apt install ruby ruby-dev libgtk-4-dev libadwaita-1-dev
```

### Installing dependencies on Arch Linux:

```bash
sudo pacman -S ruby gtk4 libadwaita
```

## Installation

1. Install Ruby gems:

```bash
bundle install
```

2. Run the application:

```bash
./bin/notejot
# or
bundle exec rake run
```

## Features

- **Simple Note Management**: Create, edit, and organize notes quickly
- **Tagging System**: Organize notes with custom tags (colors and icons)
- **Search**: Full-text search across note titles and content
- **Geo-Location**: Capture and display notes with location addresses
- **Reminders**: Daily streak reminders and scheduled weekly notifications
- **Statistics**: Track journaling metrics (entries this year, days journaled, total words)
- **Trash System**: Soft delete with recovery capability
- **Data Sync**: Optional folder-based sync (compatible with Nextcloud-like systems)
- **Light/Dark Themes**: Responsive to system dark mode preferences

## Project Structure

```
lib/
├── notejot.rb                    # Main loader
└── notejot/
    ├── application.rb            # Main application class
    ├── window.rb                 # Main window
    ├── models/
    │   ├── tag.rb                # Tag model
    │   ├── entry.rb              # Entry model
    │   └── data_manager.rb       # Data persistence
    ├── views/
    │   ├── sidebar.rb            # Navigation sidebar
    │   ├── entries_view.rb       # Entry list view
    │   ├── entry_editor_view.rb  # Note editor
    │   ├── insights_view.rb      # Statistics dashboard
    │   ├── places_view.rb        # Locations view
    │   ├── empty_state_view.rb   # Empty state UI
    │   └── deleted_empty_state_view.rb
    ├── dialogs/
    │   ├── add_tag_dialog.rb     # Create/edit tag
    │   ├── entry_tags_dialog.rb  # Select entry tags
    │   ├── entry_images_dialog.rb # Manage entry images
    │   └── entry_location_dialog.rb # Set entry location
    ├── services/
    │   └── reminder_service.rb   # Notifications service
    ├── settings/
    │   ├── settings_manager.rb   # Settings persistence
    │   └── settings_window.rb    # Settings UI
    └── widgets/
        ├── tag_row.rb            # Tag list item
        └── welcome_screen.rb     # Onboarding screen
```

## Data Storage

Data is stored in `~/.local/share/io.github.lainsce.Notejot/`:

- `entries.json` - Notes data
- `tags.json` - Tags data
- `settings.json` - User preferences
- `media/` - Attached images

## Original Credits

Originally developed in Vala by [Lains](https://github.com/lainsce).

Ruby conversion maintains compatibility with the original data format.

## License

GPL-3.0
