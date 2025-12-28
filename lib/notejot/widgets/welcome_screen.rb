# frozen_string_literal: true

require 'gtk4'
require 'adwaita'

module Notejot
  # Welcome/onboarding screen for first-time users
  class WelcomeScreen < Adw::Window
    type_register

    signal_new('finished', GLib::Signal::RUN_FIRST, nil, nil)

    def initialize(parent)
      super(transient_for: parent, modal: true, default_width: 500, default_height: 600)

      set_title('Welcome to Notejot')
      setup_ui
    end

    private

    def setup_ui
      content = Gtk::Box.new(:vertical, 24)
      content.margin_start = 48
      content.margin_end = 48
      content.margin_top = 48
      content.margin_bottom = 48
      content.halign = :center
      content.valign = :center
      set_content(content)

      # App icon
      icon = Gtk::Image.new(icon_name: 'io.github.lainsce.Notejot', pixel_size: 128)
      content.append(icon)

      # Title
      title = Gtk::Label.new('Welcome to Notejot')
      title.add_css_class('title-1')
      content.append(title)

      # Subtitle
      subtitle = Gtk::Label.new('Your simple note-taking companion')
      subtitle.add_css_class('title-3')
      subtitle.add_css_class('dim-label')
      content.append(subtitle)

      # Features list
      features_box = Gtk::Box.new(:vertical, 16)
      features_box.margin_top = 24
      content.append(features_box)

      add_feature_row(features_box, 'list-add-symbolic', 'Create Entries',
                      'Capture your thoughts quickly with a simple, focused editor.')

      add_feature_row(features_box, 'tag-symbolic', 'Organize with Tags',
                      'Group related notes with colorful tags and icons.')

      add_feature_row(features_box, 'alarm-symbolic', 'Keep Your Streak',
                      'Enable reminders to build a daily writing habit.')

      # Get Started button
      start_button = Gtk::Button.new(label: 'Get Started')
      start_button.add_css_class('suggested-action')
      start_button.add_css_class('pill')
      start_button.halign = :center
      start_button.margin_top = 24
      start_button.signal_connect('clicked') { signal_emit('finished') }
      content.append(start_button)
    end

    def add_feature_row(parent, icon_name, title, description)
      row = Gtk::Box.new(:horizontal, 16)
      row.halign = :start

      icon = Gtk::Image.new(icon_name: icon_name, pixel_size: 32)
      icon.add_css_class('accent')
      icon.valign = :start
      row.append(icon)

      text_box = Gtk::Box.new(:vertical, 4)

      title_label = Gtk::Label.new(title)
      title_label.add_css_class('title-4')
      title_label.halign = :start
      text_box.append(title_label)

      desc_label = Gtk::Label.new(description)
      desc_label.add_css_class('dim-label')
      desc_label.halign = :start
      desc_label.wrap = true
      desc_label.max_width_chars = 40
      text_box.append(desc_label)

      row.append(text_box)
      parent.append(row)
    end
  end
end
