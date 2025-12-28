# frozen_string_literal: true

require 'gtk4'
require 'adwaita'

require_relative 'window'
require_relative 'services/reminder_service'
require_relative 'widgets/welcome_screen'
require_relative 'settings/settings_manager'

module Notejot
  # Main application class
  class Application < Adw::Application
    APP_ID = 'io.github.lainsce.Notejot'

    def initialize
      super(application_id: APP_ID, flags: Gio::ApplicationFlags::DEFAULT_FLAGS)

      @reminder_service = nil
      @welcome_screen = nil
      @gsettings = nil

      signal_connect('activate') { on_activate }
      signal_connect('startup') { on_startup }
    end

    def run
      super(ARGV)
    end

    private

    def on_startup
      setup_colors
      setup_css
      setup_actions
    end

    def on_activate
      window = active_window || Window.new(self)
      window.present

      if should_show_welcome?
        show_welcome_screen(window)
      else
        start_reminder_service
      end
    end

    def setup_colors
      # Set accent colors similar to the Vala version
      # Using Adwaita's style manager
      style_manager = Adw::StyleManager.default
      # Colors are managed via CSS in the Ruby version
    end

    def setup_css
      css_provider = Gtk::CssProvider.new

      # Load the appropriate stylesheet based on dark mode
      style_manager = Adw::StyleManager.default

      if style_manager.dark?
        css_file = find_resource('style_dark.css')
      else
        css_file = find_resource('style.css')
      end

      css_provider.load_from_path(css_file) if css_file && File.exist?(css_file)

      Gtk::StyleContext.add_provider_for_display(
        Gdk::Display.default,
        css_provider,
        Gtk::STYLE_PROVIDER_PRIORITY_APPLICATION
      )

      # React to dark mode changes
      style_manager.signal_connect('notify::dark') do
        reload_css(css_provider, style_manager)
      end
    rescue StandardError => e
      warn "Failed to load CSS: #{e.message}"
    end

    def reload_css(provider, style_manager)
      css_file = if style_manager.dark?
                   find_resource('style_dark.css')
                 else
                   find_resource('style.css')
                 end

      provider.load_from_path(css_file) if css_file && File.exist?(css_file)
    rescue StandardError => e
      warn "Failed to reload CSS: #{e.message}"
    end

    def find_resource(filename)
      # Look for CSS in the data directory
      paths = [
        File.join(__dir__, '..', '..', 'data', filename),
        File.join('/usr/share/io.github.lainsce.Notejot', filename),
        File.join(Dir.home, '.local/share/io.github.lainsce.Notejot', filename)
      ]

      paths.find { |p| File.exist?(p) }
    end

    def setup_actions
      quit_action = Gio::SimpleAction.new('quit', nil)
      quit_action.signal_connect('activate') { quit }
      add_action(quit_action)

      new_entry_action = Gio::SimpleAction.new('new-entry', nil)
      new_entry_action.signal_connect('activate') do
        window = active_window
        window&.open_new_entry if window.is_a?(Window)
      end
      add_action(new_entry_action)
    end

    def should_show_welcome?
      @gsettings ||= begin
        Gio::Settings.new(APP_ID)
      rescue StandardError
        nil
      end

      @gsettings&.get_boolean('is-first-boot') || false
    rescue StandardError
      false
    end

    def show_welcome_screen(parent)
      @welcome_screen = WelcomeScreen.new(parent)
      add_window(@welcome_screen)

      @welcome_screen.signal_connect('finished') do
        mark_welcome_completed
        @welcome_screen.close
        @welcome_screen = nil
        start_reminder_service
      end

      GLib::Idle.add do
        @welcome_screen&.present
        GLib::SOURCE_REMOVE
      end
    end

    def mark_welcome_completed
      @gsettings&.set_boolean('is-first-boot', false)
    rescue StandardError => e
      warn "Failed to mark welcome completed: #{e.message}"
    end

    def start_reminder_service
      @reminder_service ||= ReminderService.new(self)
      @reminder_service.start
    end
  end
end
