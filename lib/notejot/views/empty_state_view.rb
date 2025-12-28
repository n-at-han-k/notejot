# frozen_string_literal: true

require 'gtk4'
require 'adwaita'

module Notejot
  # Empty state view when no entries exist
  class EmptyStateView < Gtk::Box
    type_register

    signal_new('add-entry-clicked', GLib::Signal::RUN_FIRST, nil, nil)

    def initialize
      super(orientation: :vertical, spacing: 12)

      halign = :center
      valign = :center
      hexpand = true
      vexpand = true

      setup_ui
    end

    def set_header_label(text)
      @header_label.text = text
    end

    private

    def setup_ui
      @header_label = Gtk::Label.new('All Entries')
      @header_label.add_css_class('title-1')
      append(@header_label)

      icon = Gtk::Image.new(icon_name: 'document-new-symbolic', pixel_size: 64)
      icon.add_css_class('dim-label')
      append(icon)

      message = Gtk::Label.new('No entries yet')
      message.add_css_class('title-2')
      append(message)

      subtitle = Gtk::Label.new('Create your first entry to get started')
      subtitle.add_css_class('dim-label')
      append(subtitle)

      button = Gtk::Button.new(label: 'Add Entry')
      button.add_css_class('suggested-action')
      button.add_css_class('pill')
      button.halign = :center
      button.margin_top = 12
      button.signal_connect('clicked') { signal_emit('add-entry-clicked') }
      append(button)
    end
  end
end
