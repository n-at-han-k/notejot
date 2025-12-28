# frozen_string_literal: true

require 'gtk4'
require 'adwaita'

module Notejot
  # Empty state view for the deleted items section
  class DeletedEmptyStateView < Gtk::Box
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
      @header_label = Gtk::Label.new('Recently Deleted')
      @header_label.add_css_class('title-1')
      append(@header_label)

      icon = Gtk::Image.new(icon_name: 'user-trash-symbolic', pixel_size: 64)
      icon.add_css_class('dim-label')
      append(icon)

      message = Gtk::Label.new('Trash is empty')
      message.add_css_class('title-2')
      append(message)

      subtitle = Gtk::Label.new('Deleted entries will appear here')
      subtitle.add_css_class('dim-label')
      append(subtitle)
    end
  end
end
